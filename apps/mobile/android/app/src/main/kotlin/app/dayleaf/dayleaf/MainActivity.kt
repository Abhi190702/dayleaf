package app.dayleaf.dayleaf

import android.Manifest
import android.app.*
import android.content.*
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import com.google.mlkit.genai.prompt.Generation
import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*
import kotlinx.coroutines.tasks.await
import java.io.File
import java.util.Calendar

class MainActivity : FlutterFragmentActivity() {
    private var qwen: QwenBridge? = null
    private val picker = registerForActivityResult(androidx.activity.result.contract.ActivityResultContracts.OpenDocument()) { uri ->
        qwen?.picked(uri)
    }
    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= 10) qwen?.release()
    }
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var running: Job? = null
    private var permission: MethodChannel.Result? = null
    override fun onCreate(state: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(state)
    }
    override fun onDestroy() {
        qwen?.close()
        qwen = null
        scope.cancel()
        super.onDestroy()
    }
    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code,names,grants)
        if (code==712) {
            permission?.success(grants.firstOrNull() == android.content.pm.PackageManager.PERMISSION_GRANTED)
            permission=null
        }
    }
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        qwen = QwenBridge(applicationContext, engine.dartExecutor.binaryMessenger) {
            picker.launch(arrayOf("*/*"))
        }
        MethodChannel(engine.dartExecutor.binaryMessenger,"dayleaf/device").setMethodCallHandler { call, result ->
            when(call.method) {
                "cancel" -> { running?.cancel(); result.success(null) }
                "permission" -> {
                    if(Build.VERSION.SDK_INT>=33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED){
                        permission=result
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS),712)
                    }else result.success(getSystemService(NotificationManager::class.java).areNotificationsEnabled())
                }
                "reminders" -> {
                    val times = (call.arguments as List<*>).filterIsInstance<String>().toSet()
                    val manager = getSystemService(NotificationManager::class.java)
                    val enabled = manager.areNotificationsEnabled() && manager.getNotificationChannel("care")?.importance != NotificationManager.IMPORTANCE_NONE
                    Reminder.replace(this, if(enabled) times else emptySet())
                    result.success(enabled)
                }
                "label","barcode" -> scope.launch {
                    try{
                        val image=InputImage.fromFilePath(this@MainActivity,Uri.fromFile(File(call.arguments as String)))
                        if(call.method=="label"){
                            val client=TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
                            try{result.success(client.process(image).await().text)}finally{client.close()}
                        }else{
                            val client=BarcodeScanning.getClient()
                            try{result.success(client.process(image).await().firstOrNull()?.rawValue)}finally{client.close()}
                        }
                    }catch(e:Exception){result.error("scan","Could not read image",null)}
                    Unit
                }
                "nano","download","generate" -> {
                    if (running?.isActive==true) {result.error("busy","Busy",null);return@setMethodCallHandler}
                    running=scope.launch{
                        try{
                            val model=Generation.getClient()
                            try{
                                if(call.method=="download") model.download().collect { }
                                if(call.method=="generate"){
                                    val text=model.generateContent(call.arguments as String).candidates.firstOrNull()?.text
                                    if(text.isNullOrBlank())result.error("empty","No response",null) else result.success(text)
                                }else result.success(when(model.checkStatus()){
                                    FeatureStatus.AVAILABLE->"Ready"
                                    FeatureStatus.DOWNLOADABLE->"Download required"
                                    FeatureStatus.DOWNLOADING->"Downloading"
                                    else->"Unavailable"
                                })
                            }finally{model.close()}
                        }catch(e:Exception){result.error("nano","Device model unavailable",null)}
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}

class Reminder : BroadcastReceiver() {
    companion object {
        private fun prefs(c:Context)=c.getSharedPreferences("alarm",0)
        private fun intent(c:Context,v:String)=PendingIntent.getBroadcast(c,v.hashCode(),Intent(c,Reminder::class.java).setAction(v),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        private fun schedule(c:Context,v:String){
            val parts=v.split(":").map{it.toInt()}
            val time=Calendar.getInstance().apply {
                if (parts.size != 5) return
                clear()
                set(parts[0],parts[1]-1,parts[2],parts[3],parts[4],0)
            }
            if(time.timeInMillis<=System.currentTimeMillis()) return
            c.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time.timeInMillis,intent(c,v))
        }
        fun replace(c:Context,times:Set<String>){
            val alarm=c.getSystemService(AlarmManager::class.java)
            prefs(c).getStringSet("times",emptySet())!!.forEach{alarm.cancel(intent(c,it))}
            c.getSystemService(NotificationManager::class.java).cancelAll()
            prefs(c).edit().putStringSet("times",times).apply()
            times.forEach{schedule(c,it)}
        }
    }
    override fun onReceive(c:Context,i:Intent){
        val times=prefs(c).getStringSet("times",emptySet())!!
        val action=i.action?:return
        if(action in times){
            if (Build.VERSION.SDK_INT >= 33 &&
                c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) return
            val manager=c.getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(NotificationChannel("care","Daily reminders",NotificationManager.IMPORTANCE_DEFAULT))
            val target=PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE)
            val n=Notification.Builder(c,"care").setSmallIcon(R.drawable.leaf).setContentTitle("Dayleaf").setContentText("A moment for your day").setContentIntent(target).setAutoCancel(true).build()
            manager.notify(501,n)
        }else times.forEach{schedule(c,it)}
    }
}
