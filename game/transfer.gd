extends Node
# Independent HTTPRequest workers. Only fully validated ranges are checkpoints.
signal finished(ok)
const WORKERS=3
const RANGE_SIZE=2097152
const PROBE=262144
const STALL_MS=20000
const RETRIES=3
var routes=[]
var parts=[]
var active={}
var rates=[]
var penalties=[]
var target=""
var total=0
var saved=0
var speed=0.0
var paused=false
var running=false
var last_bytes=0
var last_tick=0
var merge_file:FileAccess
var merge_index=0

static func cleanup(file):
	var dir=DirAccess.open(file.get_base_dir())
	if not dir:return
	for name in dir.get_files():
		var prefix=file.get_file()+".seg-"
		if not name.begins_with(prefix):continue
		var suffix=name.trim_prefix(prefix).trim_suffix(".tmp")
		if suffix.is_valid_int() and not dir.is_link(name):dir.remove(name)

func start(urls,file,size):
	stop()
	target=file
	routes=urls
	total=size
	parts=[]
	saved=0
	rates=[]
	penalties=[]
	for url in routes:
		rates.append(0.0)
		penalties.append(0)
	var dir=DirAccess.open(file.get_base_dir())
	if not dir or dir.is_link(file.get_file()) or not urls or total<=0:return false
	var offset=0
	# Balance the tail across all workers. Derive boundaries only from the
	# signed file size so a restart can reuse the exact same checkpoints.
	var remaining=maxi(0,total-WORKERS*PROBE)
	var groups=maxi(1,ceili(remaining/float(WORKERS*RANGE_SIZE)))
	var block=ceili(remaining/float(groups*WORKERS))
	while offset<total:
		var length=mini(PROBE if parts.size()<WORKERS else block,total-offset)
		var path=file+".seg-"+str(offset)
		for suffix in ["",".tmp"]:
			if dir.is_link(path.get_file()+suffix):return false
		var ready=false
		if FileAccess.file_exists(path):
			var f=FileAccess.open(path,FileAccess.READ)
			ready=f!=null and f.get_length()==length
			if f:f.close()
			if not ready and DirAccess.remove_absolute(path)!=OK:return false
		if ready:saved+=length
		parts.append({"from":offset,"length":length,"path":path,"done":ready,"attempts":0,"retry_at":0,"route":-1})
		offset+=length
	running=true
	resume()
	return true

func release(worker):
	var job=active[worker]
	active.erase(worker)
	worker.cancel_request()
	worker.queue_free()
	if FileAccess.file_exists(job.part.path+".tmp"):DirAccess.remove_absolute(job.part.path+".tmp")

func pause():
	if not running or merge_file:return
	paused=true
	for worker in active.keys():
		active[worker].part.attempts-=1
		release(worker)
	speed=0.0

func resume():
	if not running:return
	last_tick=Time.get_ticks_msec()
	last_bytes=saved
	speed=0.0
	paused=false

func stop():
	running=false
	paused=false
	for worker in active.keys():release(worker)
	if merge_file:
		merge_file.close()
		merge_file=null
		DirAccess.remove_absolute(target)

func finish(ok):
	stop()
	if ok:cleanup(target)
	finished.emit(ok)

func bytes_done():
	var n=saved
	for worker in active:n+=mini(worker.get_downloaded_bytes(),active[worker].part.length)
	return mini(n,total)

func retrying():
	return active.is_empty() and saved<total and parts.any(func(p):return not p.done and p.attempts>0)

func choose_route(p,now):
	if routes.size()==1:return 0
	if p.attempts:return 1-p.route
	# Test with useful data, not duplicate downloads. Prefer the faster source.
	if penalties[0]>now and penalties[1]<=now:return 1
	if penalties[1]>now and penalties[0]<=now:return 0
	if not rates[0] and not rates[1]:return int(p.from==PROBE)
	return int(rates[1]>rates[0])

func launch(p,now):
	var worker=HTTPRequest.new()
	add_child(worker)
	worker.use_threads=true
	worker.accept_gzip=false
	worker.download_file=p.path+".tmp"
	worker.timeout=600
	worker.body_size_limit=total
	var i=choose_route(p,now)
	p.route=i
	p.attempts+=1
	active[worker]={"part":p,"start":now,"tick":now,"size":0}
	worker.request_completed.connect(receive.bind(worker))
	var headers=["User-Agent: SuperJoker/"+str(ProjectSettings.get_setting("application/config/version")),"Accept: application/octet-stream","Range: bytes=%d-%d"%[p.from,p.from+p.length-1]]
	if worker.request(routes[i],headers)!=OK:retry(worker)

func retry(worker):
	var p=active[worker].part
	release(worker)
	var now=Time.get_ticks_msec()
	penalties[p.route]=now+30000
	rates[p.route]=0.0
	if p.attempts>RETRIES:
		finish(false)
		return
	p.retry_at=now+500*(1<<(p.attempts-1))

func receive(result,status,headers,_body,worker):
	if not active.has(worker):return
	var job=active[worker]
	var p=job.part
	if result!=HTTPRequest.RESULT_SUCCESS or status not in [200,206]:
		retry(worker)
		return
	var file=p.path+".tmp"
	var f=FileAccess.open(file,FileAccess.READ)
	var length=f.get_length() if f else -1
	if f:f.close()
	if status==200 and length==total:
		var ok=DirAccess.rename_absolute(file,target)==OK
		finish(ok)
		return
	var expected="content-range: bytes %d-%d/%d"%[p.from,p.from+p.length-1,total]
	if status!=206 or length!=p.length or not Array(headers).any(func(h):return h.to_lower().strip_edges()==expected):
		retry(worker)
		return
	if DirAccess.rename_absolute(file,p.path)!=OK:
		finish(false)
		return
	var rate=length*1000.0/maxi(1,Time.get_ticks_msec()-job.start)
	rates[p.route]=rate if not rates[p.route] else lerpf(rates[p.route],rate,0.6)
	p.done=true
	saved+=length
	release(worker)

func merge():
	if not merge_file:
		merge_file=FileAccess.open(target,FileAccess.WRITE)
		merge_index=0
		if not merge_file:
			finish(false)
			return
	var part=parts[merge_index]
	var data=FileAccess.get_file_as_bytes(part.path)
	if data.size()!=part.length or not merge_file.store_buffer(data):
		finish(false)
		return
	merge_index+=1
	if merge_index==parts.size():
		merge_file.flush()
		var ok=merge_file.get_error()==OK and merge_file.get_length()==total
		merge_file.close()
		merge_file=null
		finish(ok)

func _process(_delta):
	if not running or paused:return
	if saved==total:
		merge()
		return
	var now=Time.get_ticks_msec()
	if now-last_tick>=500:
		var n=bytes_done()
		var sample=maxi(0,n-last_bytes)*1000.0/(now-last_tick)
		speed=lerpf(speed,sample,0.35) if speed else sample
		last_bytes=n
		last_tick=now
	for worker in active.keys():
		var job=active[worker]
		var bytes=worker.get_downloaded_bytes()
		if bytes>job.size:
			job.tick=now
			job.size=bytes
		elif now-job.tick>STALL_MS:
			retry(worker)
			if not running:return
	if active.size()>=WORKERS:return
	for p in parts:
		if p.done or p.retry_at>now or active.values().any(func(j):return j.part==p):continue
		launch(p,now)
		if not running or active.size()>=WORKERS:return
