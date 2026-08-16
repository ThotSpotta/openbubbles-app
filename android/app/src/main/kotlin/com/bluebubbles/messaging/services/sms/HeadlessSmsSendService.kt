package com.bluebubbles.messaging.services.sms

import android.app.Service
import android.content.Intent
import android.os.IBinder
import android.telephony.PhoneNumberUtils
import android.util.Log
import com.bluebubbles.messaging.Constants
import com.klinker.android.send_message.Message
import com.klinker.android.send_message.Settings
import com.klinker.android.send_message.Transaction

/**
 * Handles RESPOND_VIA_MESSAGE — the "reply with a message" action the dialer offers when
 * declining an incoming call. The default SMS app is required to provide this.
 *
 * The reply is sent straight through android-smsmms rather than round-tripping to Dart,
 * because the Flutter engine may not be running when this fires. The resulting provider
 * write is picked up by telephony_plus' SMSObserver like any other outgoing message.
 */
class HeadlessSmsSendService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            handle(intent)
        } catch (e: Exception) {
            Log.e(Constants.logTag, "Failed to send quick response SMS", e)
        }
        stopSelf(startId)
        return START_NOT_STICKY
    }

    private fun handle(intent: Intent?) {
        if (intent == null || intent.action != TelephonyIntents.ACTION_RESPOND_VIA_MESSAGE) return

        val text = intent.getStringExtra(Intent.EXTRA_TEXT)?.takeIf { it.isNotBlank() } ?: return
        val recipients = extractRecipients(intent)
        if (recipients.isEmpty()) return

        val settings = Settings().apply { useSystemSending = true }
        Transaction(applicationContext, settings)
            .sendNewMessage(Message(text, recipients.toTypedArray()), Transaction.NO_THREAD_ID)
    }

    /**
     * The recipient list rides in the intent's `sms:`/`smsto:` URI, semicolon-separated per
     * the RESPOND_VIA_MESSAGE contract.
     */
    private fun extractRecipients(intent: Intent): List<String> {
        val uri = intent.data ?: return emptyList()
        val scheme = uri.scheme?.lowercase()
        if (scheme != "sms" && scheme != "smsto" && scheme != "mms" && scheme != "mmsto") {
            return emptyList()
        }
        val recipients = PhoneNumberUtils.replaceUnicodeDigits(uri.schemeSpecificPart ?: "")
        return recipients.split(";")
            .map { it.trim() }
            .filter { it.isNotEmpty() }
    }

    private object TelephonyIntents {
        const val ACTION_RESPOND_VIA_MESSAGE = "android.intent.action.RESPOND_VIA_MESSAGE"
    }
}
