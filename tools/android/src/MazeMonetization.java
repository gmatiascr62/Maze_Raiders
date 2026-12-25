package com.gmatiascr62.mazeraiders.monetization;

import android.app.Activity;
import android.os.SystemClock;
import android.util.Base64;
import android.util.Log;

import androidx.annotation.NonNull;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClient.BillingResponseCode;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;
import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.RequestConfiguration;
import com.google.android.gms.ads.interstitial.InterstitialAd;
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback;
import com.google.android.ump.ConsentInformation;
import com.google.android.ump.ConsentRequestParameters;
import com.google.android.ump.UserMessagingPlatform;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.PublicKey;
import java.security.Signature;
import java.security.spec.X509EncodedKeySpec;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Puente con los servicios de Google: consentimiento (UMP), anuncios intersticiales
 * (AdMob) y la compra única (Play Billing). Las reglas del juego (cada cuántas
 * partidas, qué hacer si falla) están del lado de Godot, en scripts/monetization.
 */
public class MazeMonetization extends GodotPlugin {
	private static final String TAG = "MazeMonetization";
	/** Google descarta los anuncios cargados hace más de una hora. */
	private static final long AD_LIFETIME_MSEC = 55 * 60 * 1000;

	private static final int UNKNOWN = -1;
	private static final int NOT_OWNED = 0;
	private static final int OWNED = 1;
	private static final int PENDING = 2;

	// Se usan solo desde el hilo principal de Android, salvo donde es volatile.
	private boolean childDirected;
	private boolean adsStarted;
	private boolean adLoading;
	private volatile InterstitialAd ad;
	private volatile long adLoadedAt;
	private volatile boolean privacyOptionsRequired;

	private BillingClient billing;
	private String productId = "";
	private String publicKey = "";
	private ProductDetails product;

	public MazeMonetization(Godot godot) {
		super(godot);
	}

	@NonNull
	@Override
	public String getPluginName() {
		return TAG;
	}

	@NonNull
	@Override
	public Set<SignalInfo> getPluginSignals() {
		Set<SignalInfo> signals = new HashSet<>();
		signals.add(new SignalInfo("consent_finished", Boolean.class));
		signals.add(new SignalInfo("interstitial_loaded"));
		signals.add(new SignalInfo("interstitial_failed", String.class));
		signals.add(new SignalInfo("interstitial_closed"));
		signals.add(new SignalInfo("price_received", String.class));
		signals.add(new SignalInfo("ownership_received", Integer.class));
		signals.add(new SignalInfo("purchase_failed", Integer.class));
		return signals;
	}

	private void onMain(Runnable action) {
		Activity activity = getActivity();
		if (activity != null) {
			activity.runOnUiThread(action);
		}
	}

	// --- Consentimiento ---

	/** Actualiza el consentimiento, muestra el formulario si hace falta e inicia los anuncios. */
	@UsedByGodot
	public void startAds(boolean forChildren) {
		onMain(() -> {
			childDirected = forChildren;
			Activity activity = getActivity();
			ConsentInformation info = UserMessagingPlatform.getConsentInformation(activity);
			ConsentRequestParameters parameters = new ConsentRequestParameters.Builder()
					.setTagForUnderAgeOfConsent(forChildren)
					.build();
			info.requestConsentInfoUpdate(activity, parameters,
					() -> UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity, error -> {
						if (error != null) {
							Log.w(TAG, "Formulario de consentimiento: " + error.getMessage());
						}
						finishConsent(info);
					}),
					error -> {
						Log.w(TAG, "Consentimiento: " + error.getMessage());
						finishConsent(info);
					});
		});
	}

	private void finishConsent(ConsentInformation info) {
		privacyOptionsRequired = info.getPrivacyOptionsRequirementStatus()
				== ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED;
		if (!info.canRequestAds()) {
			emitSignal("consent_finished", false);
			return;
		}
		if (adsStarted) {
			emitSignal("consent_finished", true);
			return;
		}
		adsStarted = true;
		RequestConfiguration.Builder configuration = new RequestConfiguration.Builder()
				.setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_G);
		if (childDirected) {
			configuration.setTagForChildDirectedTreatment(
					RequestConfiguration.TAG_FOR_CHILD_DIRECTED_TREATMENT_TRUE);
		}
		MobileAds.setRequestConfiguration(configuration.build());
		Activity activity = getActivity();
		new Thread(() -> MobileAds.initialize(activity,
				status -> emitSignal("consent_finished", true))).start();
	}

	/** La ley de algunas regiones exige poder cambiar la decisión más tarde. */
	@UsedByGodot
	public boolean isPrivacyOptionsRequired() {
		return privacyOptionsRequired;
	}

	@UsedByGodot
	public void showPrivacyOptions() {
		onMain(() -> UserMessagingPlatform.showPrivacyOptionsForm(getActivity(), error -> {
			if (error != null) {
				Log.w(TAG, "Opciones de privacidad: " + error.getMessage());
			}
		}));
	}

	// --- Anuncios ---

	@UsedByGodot
	public void loadInterstitial(String adUnitId) {
		onMain(() -> {
			if (!adsStarted || adLoading || isInterstitialReady()) {
				return;
			}
			adLoading = true;
			InterstitialAd.load(getActivity(), adUnitId, new AdRequest.Builder().build(),
					new InterstitialAdLoadCallback() {
						@Override
						public void onAdLoaded(@NonNull InterstitialAd loaded) {
							adLoading = false;
							adLoadedAt = SystemClock.elapsedRealtime();
							ad = loaded;
							emitSignal("interstitial_loaded");
						}

						@Override
						public void onAdFailedToLoad(@NonNull LoadAdError error) {
							adLoading = false;
							ad = null;
							emitSignal("interstitial_failed", error.getMessage());
						}
					});
		});
	}

	@UsedByGodot
	public boolean isInterstitialReady() {
		return ad != null && SystemClock.elapsedRealtime() - adLoadedAt < AD_LIFETIME_MSEC;
	}

	/** Siempre termina con interstitial_closed, se haya podido mostrar o no. */
	@UsedByGodot
	public void showInterstitial() {
		onMain(() -> {
			InterstitialAd current = ad;
			ad = null;
			if (current == null) {
				emitSignal("interstitial_closed");
				return;
			}
			current.setFullScreenContentCallback(new FullScreenContentCallback() {
				@Override
				public void onAdDismissedFullScreenContent() {
					emitSignal("interstitial_closed");
				}

				@Override
				public void onAdFailedToShowFullScreenContent(@NonNull AdError error) {
					Log.w(TAG, "No se pudo mostrar el anuncio: " + error.getMessage());
					emitSignal("interstitial_closed");
				}
			});
			current.show(getActivity());
		});
	}

	// --- Compra ---

	/** `licenseKey` es la clave pública de Play Console; vacía, no se comprueba la firma. */
	@UsedByGodot
	public void startBilling(String product, String licenseKey) {
		onMain(() -> {
			if (billing != null) {
				return;
			}
			productId = product;
			publicKey = licenseKey;
			billing = BillingClient.newBuilder(getActivity())
					.setListener(this::onPurchasesUpdated)
					.enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
					.enableAutoServiceReconnection()
					.build();
			billing.startConnection(new BillingClientStateListener() {
				@Override
				public void onBillingSetupFinished(@NonNull BillingResult result) {
					if (result.getResponseCode() == BillingResponseCode.OK) {
						refreshPurchases();
					} else {
						Log.w(TAG, "Tienda no disponible: " + result.getDebugMessage());
						emitSignal("ownership_received", UNKNOWN);
					}
				}

				@Override
				public void onBillingServiceDisconnected() {
					// La biblioteca se reconecta sola en la siguiente consulta.
				}
			});
		});
	}

	/** Consulta el precio y si la cuenta ya tiene la compra. */
	@UsedByGodot
	public void refreshPurchases() {
		if (billing == null) {
			emitSignal("ownership_received", UNKNOWN);
			return;
		}
		QueryProductDetailsParams query = QueryProductDetailsParams.newBuilder()
				.setProductList(Collections.singletonList(QueryProductDetailsParams.Product.newBuilder()
						.setProductId(productId)
						.setProductType(BillingClient.ProductType.INAPP)
						.build()))
				.build();
		billing.queryProductDetailsAsync(query, (result, response) -> {
			if (result.getResponseCode() != BillingResponseCode.OK) {
				return;
			}
			for (ProductDetails details : response.getProductDetailsList()) {
				ProductDetails.OneTimePurchaseOfferDetails offer = details.getOneTimePurchaseOfferDetails();
				if (offer != null) {
					product = details;
					emitSignal("price_received", offer.getFormattedPrice());
				}
			}
		});
		billing.queryPurchasesAsync(
				QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build(),
				(result, purchases) -> emitSignal("ownership_received",
						result.getResponseCode() == BillingResponseCode.OK ? ownership(purchases) : UNKNOWN));
	}

	@UsedByGodot
	public void buy() {
		onMain(() -> {
			if (billing == null || product == null) {
				emitSignal("purchase_failed", BillingResponseCode.ITEM_UNAVAILABLE);
				return;
			}
			BillingResult result = billing.launchBillingFlow(getActivity(), BillingFlowParams.newBuilder()
					.setProductDetailsParamsList(Collections.singletonList(
							BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(product).build()))
					.build());
			if (result.getResponseCode() != BillingResponseCode.OK) {
				onPurchasesUpdated(result, null);
			}
		});
	}

	private void onPurchasesUpdated(BillingResult result, List<Purchase> purchases) {
		int code = result.getResponseCode();
		if (code == BillingResponseCode.OK && purchases != null) {
			emitSignal("ownership_received", ownership(purchases));
		} else if (code == BillingResponseCode.ITEM_ALREADY_OWNED) {
			refreshPurchases();
		} else {
			emitSignal("purchase_failed", code);
		}
	}

	private int ownership(List<Purchase> purchases) {
		int state = NOT_OWNED;
		for (Purchase purchase : purchases) {
			if (!purchase.getProducts().contains(productId) || !isGenuine(purchase)) {
				continue;
			}
			if (purchase.getPurchaseState() == Purchase.PurchaseState.PURCHASED) {
				acknowledge(purchase);
				return OWNED;
			}
			if (purchase.getPurchaseState() == Purchase.PurchaseState.PENDING) {
				state = PENDING;
			}
		}
		return state;
	}

	/** Sin este aviso Google devuelve el dinero a los tres días. Se reintenta en cada consulta. */
	private void acknowledge(Purchase purchase) {
		if (purchase.isAcknowledged()) {
			return;
		}
		billing.acknowledgePurchase(
				AcknowledgePurchaseParams.newBuilder().setPurchaseToken(purchase.getPurchaseToken()).build(),
				result -> {
					if (result.getResponseCode() != BillingResponseCode.OK) {
						Log.w(TAG, "Confirmación de compra: " + result.getDebugMessage());
					}
				});
	}

	private boolean isGenuine(Purchase purchase) {
		if (publicKey.isEmpty()) {
			return true;
		}
		try {
			PublicKey key = KeyFactory.getInstance("RSA").generatePublic(
					new X509EncodedKeySpec(Base64.decode(publicKey, Base64.DEFAULT)));
			Signature signature = Signature.getInstance("SHA1withRSA");
			signature.initVerify(key);
			signature.update(purchase.getOriginalJson().getBytes(StandardCharsets.UTF_8));
			return signature.verify(Base64.decode(purchase.getSignature(), Base64.DEFAULT));
		} catch (Exception e) {
			Log.e(TAG, "No se pudo comprobar la firma de la compra", e);
			return false;
		}
	}
}
