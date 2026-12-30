extends Node

const ROOT="https://github.com/ck2004ck/super-joker/releases/"
const VERSION=preload("res://release_key.gd")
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

var SUFFIX={}
var arch=""
var linux_format=""
var bridge
var pending_android=false
const Transfer=preload("res://transfer.gd")
var transfer=Transfer.new()

static func architecture():
	if OS.has_feature("arm64"):return "arm64"
	if OS.has_feature("arm32"):return "arm32"
	if OS.has_feature("x86_32") or OS.has_feature("32"):return "x86"
	return "x64"

static func targets(cpu,fmt):
	return {"Windows":"windows-"+cpu+".exe","macOS":"macos-"+cpu+".dmg","Android":"android-"+cpu+".apk","Linux":"linux-"+cpu+"."+fmt,"iOS":"ios-unsigned.ipa"}

func setup_platform():
	arch=architecture()
	var dir=OS.get_executable_path().get_base_dir()
	linux_format="tar.gz"
	if platform=="Linux":
		if OS.has_environment("APPIMAGE"):linux_format="AppImage"
		elif FileAccess.file_exists(dir.path_join("deb")):linux_format="deb"
		elif FileAccess.file_exists(dir.path_join("rpm")):linux_format="rpm"
	if platform=="Android":bridge=host.net.discovery.android
	SUFFIX=targets(arch,linux_format)

func release_notes():
	if not OS.has_feature("release") or OS.has_feature("editor") or DisplayServer.get_name()=="headless":return
	var before=host.prefs.get_value("updates","seen","")
	if before==current or host.page!="main" or host.dialog.visible:return
	host.prefs.set_value("updates","seen",current)
	host.prefs.save(host.prefs_path)
	if before=="" and not host.prefs.has_section_key("updates","checked"):return
	var notes=tr2("德州牌桌改版 · 中文快捷下注 · 全下确认\n自定义背景、局内设置与星光特效","New Hold’em layout, bet presets and all-in confirmation\nCustom backgrounds, table settings and sparkles")
	if platform=="iOS":notes+=tr2("\niPhone 和 iPad 支持 Bonjour 房间发现","\nBonjour room discovery on iPhone and iPad")
	message(tr2("更新日志","What's new")+" · "+current,notes)

func setup(t):
	host=t
	add_child(transfer)
	transfer.finished.connect(downloaded)
	setup_platform()
	if not platform in SUFFIX:return
	refresh_label(host)
	release_notes.call_deferred()
	if OS.has_feature("release") and not OS.has_feature("editor"):cleanup.call_deferred()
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
	if t.page=="settings":
		entry_button.text+="\n"+platform+" · "+arch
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
	host.prefs.save(host.prefs_path)
	fetch(ROOT+"latest/download/update.json?check="+str(int(Time.get_unix_time_from_system())))

func fetch(url):
	request=HTTPRequest.new()
	add_child(request)
	request.use_threads=true
	request.accept_gzip=false
	request.timeout=25
	request.body_size_limit=32768
	var headers=["User-Agent: SuperJoker/"+current]
	request.request_completed.connect(completed.bind(request))
	if request.request(url,headers)!=OK:failed()

func release_request():
	if request:
		request.cancel_request()
		request.queue_free()
		request=null

func cancel():
	if waiting:return
	release_request()
	transfer.stop()
	downloading=false
	pending_android=false
	if tmp!="" and FileAccess.file_exists(tmp+".part"):DirAccess.remove_absolute(tmp+".part")
	host.dialog.dismiss()

func asset():
	return available.files[SUFFIX[platform]]

func asset_name():
	return "SuperJoker-"+available.version+"-"+SUFFIX[platform]

func completed(result,status,_headers,body,source):
	if source!=request:return
	release_request()
	if result!=HTTPRequest.RESULT_SUCCESS or status!=200:
		if status==404:failed(tr2("版本文件尚未发布，请稍后重试。","Release file unavailable (404). Please try later."))
		elif status>=400:failed(tr2("更新服务器返回错误 ","Update server error ")+str(status))
		elif result==HTTPRequest.RESULT_TIMEOUT:failed(tr2("连接 GitHub 超时，稍后可重试。","GitHub timed out. Please retry later."))
		elif result==HTTPRequest.RESULT_CANT_RESOLVE:failed(tr2("无法解析 GitHub 地址，请检查 DNS。","Cannot resolve GitHub. Check DNS."))
		elif result==HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:failed(tr2("安全连接失败，请检查系统时间。","TLS failed. Check your system clock."))
		else:failed()
		return
	var info=verified(body.get_string_from_utf8())
	if info.is_empty():
		failed(tr2("更新清单未通过签名验证。","Invalid update signature."))
		return
	if not newer(info.version,current):
		available={}
		if not silent:message(tr2("已是最新版本","Up to date"),"v"+current)
		return
	if silent and host.prefs.get_value("updates","skip","")==info.version:return
	available=info
	refresh_label(host)
	if not silent:offer()

static func validate_file(path,item):
	var f=FileAccess.open(path,FileAccess.READ)
	return f!=null and f.get_length()==int(item.size) and FileAccess.get_sha256(path)==item.sha256

func message(title,body):
	host.dialog.present(host,title,body,[[tr2("知道了","OK"),cancel,host.SKY]],cancel)

func skip_version():
	host.prefs.set_value("updates","skip",available.version)
	host.prefs.save(host.prefs_path)
	available={}
	refresh_label(host)
	cancel()

func managed():
	return platform=="Linux" and linux_format in ["deb","rpm"]

func hint():
	if platform=="iOS":return tr2("未签名 IPA，需重新自签","Unsigned IPA • Sign before installing")
	if platform=="Android" or managed():return tr2("校验后请在系统窗口确认安装","Confirm installation in the system dialog")
	return tr2("校验后自动退出、安装并重启","Closes and restarts after verification")

func offer():
	var item=available.files.get(SUFFIX.get(platform,""),{})
	if not item is Dictionary or item.get("name")!=asset_name() or not item.get("sha256") is String or item.sha256.length()!=64 or int(item.get("size",0))<=0 or int(item.size)>536870912:
		message(tr2("暂不可用","Unavailable"),tr2("暂无适合此设备的安装包。","No package for this device."))
		return
	var action=tr2("前往下载","Download") if platform=="iOS" else tr2("立即更新","Update now")
	var notes=str(available.get("notes","")).replace("\n"," ").left(32)
	var body="v%s → v%s    ·    %s %s    ·    %.1f MB\n%s\n%s"%[current,available.version,platform,arch,item.size/1048576.0,notes,hint()]
	host.dialog.present(host,tr2("发现新版本","Update available"),body,[[tr2("跳过此版","Skip version"),skip_version,host.PANE],[tr2("稍后再说","Later"),cancel,host.SKY],[action,browser if platform=="iOS" else download,host.JADE]],cancel)

func browser():
	var url=ROOT+"tag/v"+available.version
	if OS.shell_open(url)!=OK:
		DisplayServer.clipboard_set(url)
		message(tr2("无法打开浏览器","Cannot open browser"),tr2("下载地址已复制。","Release link copied."))
	else:cancel()

func app_path():
	if platform=="Linux" and linux_format=="AppImage":return OS.get_environment("APPIMAGE")
	var exe=OS.get_executable_path()
	return exe.get_base_dir().get_base_dir().get_base_dir() if platform=="macOS" else exe

func folder_path():
	if platform=="Android" or managed():return OS.get_user_data_dir()
	return app_path().get_base_dir()

func valid_stage(path):
	if path=="" or path.get_base_dir()!=folder_path():return false
	var nonce=path.get_file().trim_prefix(".superjoker-")
	if not path.get_file().begins_with(".superjoker-") or nonce.length()!=24 or not nonce.is_valid_hex_number():return false
	var parent=DirAccess.open(folder_path())
	return parent and parent.dir_exists(path.get_file()) and not parent.is_link(path.get_file())

func filename():
	if managed():return "new."+linux_format
	return {"Windows":"new.exe","macOS":"new.dmg","Android":"new.apk","Linux":"new.bin"}[platform]

func cached_stage():
	return str(host.prefs.get_value("updates","cache",""))

func clear_cache():
	var path=cached_stage()
	if valid_stage(path) and not FileAccess.file_exists(path.path_join("ready")):
		Transfer.cleanup(path.path_join(filename()))
		for name in [filename(),filename()+".part"]:
			if FileAccess.file_exists(path.path_join(name)):DirAccess.remove_absolute(path.path_join(name))
		DirAccess.remove_absolute(path)
	host.prefs.set_value("updates","cache","")
	host.prefs.save(host.prefs_path)

func download():
	silent=false
	if OS.has_feature("editor") or not OS.has_feature("release"):
		browser()
		return
	var folder=folder_path()
	var dir=DirAccess.open(folder)
	stage=cached_stage()
	if not valid_stage(stage) or host.prefs.get_value("updates","digest","")!=asset().sha256 or FileAccess.file_exists(stage.path_join("ready")):
		clear_cache()
		stage=folder.path_join(".superjoker-"+Crypto.new().generate_random_bytes(12).hex_encode())
		if not dir or dir.get_space_left()<int(asset().size)*5 or DirAccess.make_dir_absolute(stage)!=OK:
			stage=""
			failed(tr2("安装位置不可写或空间不足，请手动下载。","Check disk space and permissions, or download manually."))
			return
		host.prefs.set_value("updates","cache",stage)
		host.prefs.set_value("updates","digest",asset().sha256)
		host.prefs.set_value("updates","target",available.version)
		host.prefs.save(host.prefs_path)
	tmp=stage.path_join(filename())
	var cache=DirAccess.open(stage)
	if not cache or cache.is_link(filename()) or cache.is_link(filename()+".part"):
		failed(tr2("暂存目录不可用。","Invalid cache directory."))
		return
	downloading=true
	if FileAccess.file_exists(tmp):
		if validate_file(tmp,asset()):
			downloaded(true)
			return
		if DirAccess.remove_absolute(tmp)!=OK:
			failed(tr2("无法清理未完成的安装包","Cannot remove incomplete package"))
			return
	if not transfer.start(routes(),tmp,int(asset().size)):
		failed(tr2("无法创建下载缓存","Could not prepare download cache"))
		return
	download_dialog()

func routes():
	var urls=[ROOT+"download/v"+available.version+"/"+asset().name]
	# Only accept a numeric ID from the signed manifest, never an arbitrary URL.
	var id=asset().get("github_id","")
	if id is String and id.is_valid_int() and id.length()<=18 and str(int(id))==id and int(id)>0:
		urls.append("https://api.github.com/repos/ck2004ck/super-joker/releases/assets/"+id)
	return urls

func download_dialog():
	var paused=transfer.paused
	var title=tr2("已暂停","Paused") if paused else tr2("正在下载更新","Downloading update")
	var toggle=tr2("继续下载","Resume") if paused else tr2("暂停","Pause")
	host.dialog.present(host,title,asset_name(),[[tr2("取消下载","Cancel download"),cancel,host.PANE],[toggle,toggle_pause,host.JADE]],cancel,0.0)
	progress()

func toggle_pause():
	if not downloading or transfer.merge_file:return
	if transfer.paused:transfer.resume()
	else:transfer.pause()
	download_dialog()

func progress():
	var done=transfer.bytes_done()
	var ratio=done/float(asset().size)
	var rate=transfer.speed
	var state=tr2("测速中…","Measuring…")
	if transfer.paused:state=tr2("完整分段已保存","Completed parts saved")
	elif done>=int(asset().size):state=tr2("正在合并…","Assembling…")
	elif transfer.retrying():state=tr2("连接中断 · 正在重试","Interrupted · Retrying")
	elif rate>=1024:
		var eta=ceili((int(asset().size)-done)/rate)
		var speed_label="%.1f MB/s"%(rate/1048576.0) if rate>=1048576 else "%.0f KB/s"%(rate/1024.0)
		state=speed_label+tr2(" · 预计剩余 "," · ETA ")+"%02d:%02d"%[int(eta/60),eta%60]
	host.dialog.progress=ratio
	host.dialog.detail="v%s   ·   %d%%   ·   %.1f / %.1f MB\n%s"%[available.version,int(100*ratio),done/1048576.0,asset().size/1048576.0,state]
	host.dialog.queue_redraw()

func downloaded(ok):
	if not ok:
		failed(tr2("下载中断，已保留完整分段，请重试。","Interrupted. Completed parts saved. Retry to resume."))
		return
	host.dialog.present(host,tr2("校验更新包","Verifying update"),tr2("正在检查完整性…","Checking file integrity…"),[])
	await get_tree().process_frame
	if not validate_file(tmp,asset()):
		DirAccess.remove_absolute(tmp)
		failed(tr2("文件校验失败，未安装。","Invalid download. Nothing installed."))
		return
	downloading=false
	install()

func android_install():
	if not bridge or not Engine.has_singleton("AndroidRuntime") or not validate_file(tmp,asset()) or not bridge.installUpdate(Engine.get_singleton("AndroidRuntime").getActivity(),tmp,available.version):
		failed(tr2("无法打开系统安装器。","Installer unavailable."))
		return
	if bridge.updateStatus()=="permission":
		host.dialog.present(host,tr2("安装权限","Install permission"),tr2("允许本应用安装后，返回并继续。","Allow installs, then return here."),[[tr2("取消","Cancel"),cancel,host.PANE],[tr2("继续安装","Continue"),android_install,host.JADE]],cancel)
		return
	pending_android=true
	host.dialog.present(host,tr2("安装更新","Install update"),hint(),[[tr2("关闭","Close"),cancel,host.PANE]],cancel)

func _process(_dt):
	if pending_android:
		var state=bridge.updateStatus()
		if state=="failed":failed(tr2("安装取消或失败。","Installation canceled or failed."))
		elif state=="done":message(tr2("安装完成","Installed"),tr2("请重新打开应用。","Please relaunch the app."));pending_android=false
	if downloading and transfer.running:progress()
	if not waiting:return
	if FileAccess.file_exists(stage.path_join("ready")) and OS.is_process_running(helper_pid):
		waiting=false
		host.prefs.set_value("updates","backup",stage)
		host.prefs.save(host.prefs_path)
		get_tree().quit()
	elif not OS.is_process_running(helper_pid) or Time.get_ticks_msec()-started>60000:
		waiting=false
		failed(tr2("未能准备安装，请手动下载。","Installer unavailable. Please download manually."))

func install():
	if platform=="Android":
		android_install()
		return
	if managed():
		if OS.shell_open("file://"+tmp)!=OK:failed(tr2("请用软件中心打开下载包。","Open the package in Software Center."))
		else:message(tr2("安装更新","Install update"),hint())
		return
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
	var args=[str(OS.get_process_id()),app_path(),stage,asset().sha256,available.version]
	if platform=="Linux":
		var script=stage.path_join("update.sh")
		if DirAccess.copy_absolute(OS.get_executable_path().get_base_dir().path_join("update.sh"),script)!=OK:
			failed(tr2("找不到更新脚本，请完整解压。","Please extract the entire portable package."))
			return
		helper="/bin/bash"
		args.push_front(script)
	helper_pid=OS.create_process(helper,args)
	if helper_pid<=0:
		failed(tr2("无法启动安装助手。","Cannot start installer."))
		return
	waiting=true
	started=Time.get_ticks_msec()
	host.dialog.present(host,tr2("准备安装","Preparing update"),tr2("检查完成后游戏将自动退出。","The game will close after verification."),[])

# Clean only the known files in our own staging directory after a successful launch.
func cleanup():
	if host.prefs.get_value("updates","target","")==current:clear_cache()
	var folder=str(host.prefs.get_value("updates","backup",""))
	if not valid_stage(folder):return
	var marker=folder.path_join("ready")
	if not FileAccess.file_exists(marker) or FileAccess.get_file_as_string(marker)!=current:return
	if platform=="macOS":
		OS.create_process(OS.get_executable_path().get_base_dir().path_join("SuperJokerUpdate"),["cleanup",folder,current])
	elif platform in ["Windows","Linux"]:
		if platform=="Windows":await get_tree().create_timer(2.0).timeout
		for item in (["old.exe","Installer.exe","ready"] if platform=="Windows" else ["old.bin","update.sh","ready"]):
			DirAccess.remove_absolute(folder.path_join(item))
		DirAccess.remove_absolute(folder)
	host.prefs.set_value("updates","backup","")
	host.prefs.save(host.prefs_path)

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
