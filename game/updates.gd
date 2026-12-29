extends Node

const ROOT="https://github.com/ck2004ck/super-joker/releases/"
const VERSION=preload("res://release_key.gd")
var SUFFIX={"Windows":"Windows-x64.exe","macOS":"macOS-universal.zip","Android":"Android.apk","iOS":"iOS-unsigned.ipa"}
var host
var request:HTTPRequest
var current=ProjectSettings.get_setting("application/config/version")
var platform=OS.get_name()
var available={}
var entry_button:Button
var silent=false
var downloading=false
var started=0
var tmp=""
var stage=""
var helper_pid=-1
var waiting=false

func setup(t):
	host=t
	if OS.has_feature("x86_32") or OS.has_feature("32"):SUFFIX.Windows="Windows-x86.exe"
	if OS.has_feature("arm32"):SUFFIX.Android="Android-ARMv7.apk"
	if OS.has_feature("arm64"):SUFFIX.Android="Android-ARMv8.apk"
	if OS.has_feature("x86_64"):SUFFIX.macOS="macOS-Intel.zip"
	if OS.has_feature("arm64"):SUFFIX.macOS="macOS-AppleSilicon.zip"
	if not platform in SUFFIX:return
	if platform in ["Windows","macOS"] and OS.has_feature("release") and not OS.has_feature("editor"):cleanup.call_deferred()
	if host.cfg.auto_update and DisplayServer.get_name()!="headless":
		var now=int(Time.get_unix_time_from_system())
		var last=int(host.prefs.get_value("updates","checked",0))
		if last>now or now-last>=86400:check(true)

func entry(t,x,y,w,h):
	entry_button=t.btn("",x,y,w,h,check,t.NIGHT,17)
	refresh_label(t)

func refresh_label(t):
	if not is_instance_valid(entry_button):return
	entry_button.text="v"+str(current)+"  ·  "+t.tr2("检查更新","Check updates")
	if not available.is_empty():
		entry_button.text="●  "+entry_button.text
		entry_button.add_theme_color_override("font_color",t.RED)

static func parts(s):
	if not s is String:return []
	var v=s.split(".")
	if v.size()!=3:return []
	var result=[]
	for n in v:
		if n.length()>6 or not n.is_valid_int() or str(int(n))!=n or int(n)<0:return []
		result.append(int(n))
	return result

static func newer(a,b):
	var left=parts(a)
	var right=parts(b)
	if left.is_empty() or right.is_empty():return false
	for i in 3:
		if left[i]!=right[i]:return left[i]>right[i]
	return false

static func verified(raw):
	var doc=JSON.parse_string(raw)
	if not doc is Dictionary or not doc.get("payload") is String or not doc.get("signature") is String:return {}
	var data=Marshalls.base64_to_raw(doc.payload)
	var signature=Marshalls.base64_to_raw(doc.signature)
	if signature.size()!=384 or data.is_empty():return {}
	var key=CryptoKey.new()
	var pem="-----BEGIN PUBLIC KEY-----\n"+VERSION.SPKI+"\n-----END PUBLIC KEY-----\n"
	if key.load_from_string(pem,true)!=OK:return {}
	var hash=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	if not Crypto.new().verify(HashingContext.HASH_SHA256,hash.finish(),signature,key):return {}
	var info=JSON.parse_string(data.get_string_from_utf8())
	if not info is Dictionary or parts(info.get("version")).is_empty() or not info.get("files") is Dictionary:return {}
	return info

func tr2(c,e):
	return host.tr2(c,e)

func check(background=false):
	if downloading or waiting:return
	silent=background
	if not silent:
		host.dialog.present(host,tr2("检查更新","Check updates"),tr2("正在连接 GitHub…","Connecting to GitHub…"),[[tr2("取消","Cancel"),cancel,host.PANE]],cancel)
	if request:return
	host.prefs.set_value("updates","checked",int(Time.get_unix_time_from_system()))
	host.prefs.save("user://settings.cfg")
	fetch(ROOT+"latest/download/update.json?check="+str(int(Time.get_unix_time_from_system())),false)

func fetch(url,file):
	request=HTTPRequest.new()
	add_child(request)
	request.use_threads=true
	request.accept_gzip=false
	request.timeout=600 if file else 12
	request.body_size_limit=int(asset().size) if file else 32768
	if file:request.download_file=tmp
	request.request_completed.connect(completed)
	if request.request(url,["User-Agent: SuperJoker/"+current])!=OK:failed()

func release_request():
	if request:
		request.cancel_request()
		request.queue_free()
		request=null

func cancel():
	if waiting:return
	release_request()
	downloading=false
	if tmp!="" and FileAccess.file_exists(tmp):DirAccess.remove_absolute(tmp)
	tmp=""
	if stage!="":DirAccess.remove_absolute(stage)
	stage=""
	host.dialog.dismiss()

func asset():
	return available.files[SUFFIX[platform]]

func completed(result,status,_headers,body):
	release_request()
	if result!=HTTPRequest.RESULT_SUCCESS or status!=200:
		if status==404:failed(tr2("版本文件尚未发布或地址失效，请稍后重试。","Release file unavailable (404). Please try later."))
		elif status>=400:failed(tr2("更新服务器返回错误 ","Update server error ")+str(status))
		elif result==HTTPRequest.RESULT_TIMEOUT:failed(tr2("连接 GitHub 超时，稍后可重试。","GitHub timed out. Please retry later."))
		elif result==HTTPRequest.RESULT_CANT_RESOLVE:failed(tr2("无法解析 GitHub 地址，请检查 DNS。","Cannot resolve GitHub. Check DNS."))
		elif result==HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:failed(tr2("安全连接失败，请检查系统时间。","TLS failed. Check your system clock."))
		else:failed()
		return
	if downloading:
		downloading=false
		host.dialog.present(host,tr2("校验更新包","Verifying update"),tr2("正在检查完整性…","Checking file integrity…"),[])
		await get_tree().process_frame
		await get_tree().process_frame
		if not validate_file(tmp,asset()):
			failed(tr2("文件校验失败，未安装。","Invalid download. Nothing installed."))
			return
		install()
		return
	var info=verified(body.get_string_from_utf8())
	if info.is_empty():
		failed(tr2("更新清单未通过签名验证。","Invalid update signature."))
		return
	if not newer(info.version,current):
		available={}
		if not silent:message(tr2("已是最新版本","Up to date"),"v"+current)
		return
	available=info
	refresh_label(host)
	if not silent:offer()

static func validate_file(path,item):
	var f=FileAccess.open(path,FileAccess.READ)
	return f!=null and f.get_length()==int(item.size) and FileAccess.get_sha256(path)==item.sha256

func message(title,body):
	host.dialog.present(host,title,body,[[tr2("知道了","OK"),cancel,host.SKY]],cancel)

func offer():
	var item=available.files.get(SUFFIX.get(platform,""),{})
	if not item is Dictionary or not item.get("sha256") is String or item.sha256.length()!=64 or int(item.get("size",0))<=0 or int(item.size)>536870912:
		message(tr2("暂不可用","Unavailable"),tr2("暂无适合此设备的安装包。","No package for this device."))
		return
	var desktop=platform in ["Windows","macOS"]
	var action=tr2("立即更新","Update now") if desktop else tr2("前往下载","Download")
	var hint=tr2("下载后自动退出并安装","Game closes to install")
	if platform=="iOS":hint=tr2("未签名 IPA，需重新自签","Unsigned IPA • Sign before installing")
	if platform=="Android":hint=SUFFIX.Android+tr2(" · 下载后覆盖安装"," · Install over this version")
	var notes=str(available.get("notes","")).replace("\n"," ").left(32)
	var body="v%s → v%s    ·    %.1f MB\n%s\n%s"%[current,available.version,item.size/1048576.0,notes,hint]
	host.dialog.present(host,tr2("发现新版本","Update available"),body,[[tr2("稍后再说","Later"),cancel,host.PANE],[action,download if desktop else browser,host.JADE]],cancel)

func browser():
	var url=ROOT+"tag/v"+available.version
	if OS.shell_open(url)!=OK:
		DisplayServer.clipboard_set(url)
		message(tr2("无法打开浏览器","Cannot open browser"),tr2("下载地址已复制。","Release link copied."))
	else:cancel()

func app_path():
	var exe=OS.get_executable_path()
	return exe.get_base_dir().get_base_dir().get_base_dir() if platform=="macOS" else exe

func download():
	if OS.has_feature("editor") or not OS.has_feature("release"):
		browser()
		return
	var folder=app_path().get_base_dir()
	stage=folder.path_join(".superjoker-"+Crypto.new().generate_random_bytes(12).hex_encode())
	var dir=DirAccess.open(folder)
	if not dir or dir.get_space_left()<int(asset().size)*5 or DirAccess.make_dir_absolute(stage)!=OK:
		stage=""
		failed(tr2("安装位置不可写或空间不足，请手动下载。","Check disk space and permissions, or download manually."))
		return
	tmp=stage.path_join("new.exe" if platform=="Windows" else "new.zip")
	var name="SuperJoker-v"+available.version+"-"+SUFFIX[platform]
	downloading=true
	started=Time.get_ticks_msec()
	host.dialog.present(host,tr2("正在下载更新","Downloading update"),name,[[tr2("取消下载","Cancel download"),cancel,host.PANE]],cancel,0.0)
	fetch(ROOT+"download/v"+available.version+"/"+name,true)

func _process(_dt):
	if downloading and request:
		var done=request.get_downloaded_bytes()
		var ratio=done/float(asset().size)
		var speed=done*1000.0/maxi(1,Time.get_ticks_msec()-started)
		host.dialog.progress=ratio
		host.dialog.detail="v%s   ·   %d%%   ·   %.1f / %.1f MB   ·   %.1f MB/s\n%s"%[available.version,int(100*ratio),done/1048576.0,asset().size/1048576.0,speed/1048576.0,tr2("校验成功后将自动退出并安装","Game closes after verification")]
		host.dialog.queue_redraw()
	if not waiting:return
	if FileAccess.file_exists(stage.path_join("ready")) and OS.is_process_running(helper_pid):
		waiting=false
		host.prefs.set_value("updates","backup",stage)
		host.prefs.save("user://settings.cfg")
		get_tree().quit()
	elif not OS.is_process_running(helper_pid) or Time.get_ticks_msec()-started>60000:
		waiting=false
		failed(tr2("未能准备安装，请手动下载。","Installer unavailable. Please download manually."))

func install():
	var helper=OS.get_executable_path().get_base_dir().path_join("SuperJokerUpdate")
	if platform=="Windows":
		helper=stage.path_join("Installer.exe")
		var bytes=FileAccess.get_file_as_bytes("res://installer.sjbin")
		var f=FileAccess.open(helper,FileAccess.WRITE)
		if not f or bytes.is_empty() or not f.store_buffer(bytes):
			failed()
			return
		f.close()
		if FileAccess.get_sha256(helper)!=FileAccess.get_sha256("res://installer.sjbin"):
			failed()
			return
	helper_pid=OS.create_process(helper,[str(OS.get_process_id()),app_path(),stage,asset().sha256,available.version])
	if helper_pid<=0:
		failed(tr2("无法启动安装助手。","Cannot start installer."))
		return
	waiting=true
	started=Time.get_ticks_msec()
	host.dialog.present(host,tr2("准备安装","Preparing update"),tr2("检查完成后游戏将自动退出。","The game will close after verification."),[])

# Clean only the known files in our own staging directory after a successful launch.
func cleanup():
	var folder=str(host.prefs.get_value("updates","backup",""))
	if folder=="" or folder.get_base_dir()!=app_path().get_base_dir():return
	var nonce=folder.get_file().trim_prefix(".superjoker-")
	if not folder.get_file().begins_with(".superjoker-") or nonce.length()!=24 or not nonce.is_valid_hex_number():return
	var parent=DirAccess.open(folder.get_base_dir())
	if not parent or parent.is_link(folder.get_file()):return
	var marker=folder.path_join("ready")
	if not FileAccess.file_exists(marker) or FileAccess.get_file_as_string(marker)!=current:return
	if platform=="macOS":
		OS.create_process(OS.get_executable_path().get_base_dir().path_join("SuperJokerUpdate"),["cleanup",folder,current])
	elif platform=="Windows":
		for item in ["old.exe","Installer.exe","ready"]:
			DirAccess.remove_absolute(folder.path_join(item))
		DirAccess.remove_absolute(folder)
	host.prefs.set_value("updates","backup","")
	host.prefs.save("user://settings.cfg")

func failed(reason=""):
	var retry_download=downloading
	cancel_if_visible()
	if silent:return
	if reason=="":reason=tr2("网络不可用或请求超时，不影响游戏。","Network unavailable. You can still play.")
	var choices=[[tr2("关闭","Close"),cancel,host.PANE]]
	if not available.is_empty():choices.append([tr2("手动下载","Manual download"),browser,host.SKY])
	choices.append([tr2("重试","Retry"),download if retry_download else check,host.JADE])
	host.dialog.present(host,tr2("更新未完成","Update incomplete"),reason,choices,cancel)

func cancel_if_visible():
	if silent:release_request()
	else:cancel()
