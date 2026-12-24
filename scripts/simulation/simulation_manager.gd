class_name SimulationManager
extends RefCounted
## Simula varias partidas en hilos de trabajo para no congelar la pantalla.


class Job:
	var settings: MatchSettings
	var result: MatchResult

	func run() -> void:
		result = MatchRunner.official_result(settings)


## `on_progress` recibe la fracción completada. Devuelve resultados en orden.
static func simulate(all_settings: Array[MatchSettings], tree: SceneTree, on_progress: Callable) -> Array[MatchResult]:
	# Se cargan en el hilo principal los recursos que usarán los demás.
	BalanceConfig.load_default()
	var jobs: Array[Job] = []
	var tasks: Array[int] = []
	for settings in all_settings:
		var job := Job.new()
		job.settings = settings
		jobs.append(job)
		tasks.append(WorkerThreadPool.add_task(job.run))
	for i in tasks.size():
		while not WorkerThreadPool.is_task_completed(tasks[i]):
			await tree.process_frame
		WorkerThreadPool.wait_for_task_completion(tasks[i])
		on_progress.call((i + 1.0) / tasks.size())
	var results: Array[MatchResult] = []
	for job in jobs:
		results.append(job.result)
	return results
