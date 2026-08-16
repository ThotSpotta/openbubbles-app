package com.bluebubbles.messaging.services.sms

import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.telephony.SmsMessage
import android.util.Log
import com.bluebubbles.messaging.Constants

/**
 * Receives SMS_DELIVER, which is only broadcast to the default SMS app.
 *
 * Once we hold the SMS role the system stops writing incoming messages into the
 * telephony provider on our behalf, so we have to insert them ourselves. The rest of
 * the pipeline is unchanged: telephony_plus' SMSObserver watches
 * `content://mms-sms/complete-conversations` and forwards whatever lands there to Dart,
 * so writing to the provider here is what keeps SMS flowing into the app.
 *
 * SMS_RECEIVED still fires for every app holding RECEIVE_SMS, so [com.bluebubbles.messaging.SMSReceiver]
 * keeps feeding SMSAuthGateway independently of this receiver.
 */
class SmsDeliverReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_DELIVER_ACTION) return

        val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
        if (messages.isEmpty()) return

        // Multipart messages arrive as several PDUs that make up one logical message.
        val body = StringBuilder()
        for (message in messages) {
            body.append(message.messageBody ?: "")
        }

        val first: SmsMessage = messages[0]
        val values = ContentValues().apply {
            put(Telephony.Sms.ADDRESS, first.displayOriginatingAddress)
            put(Telephony.Sms.BODY, body.toString())
            put(Telephony.Sms.DATE, System.currentTimeMillis())
            put(Telephony.Sms.DATE_SENT, first.timestampMillis)
            put(Telephony.Sms.PROTOCOL, first.protocolIdentifier)
            put(Telephony.Sms.REPLY_PATH_PRESENT, first.isReplyPathPresent)
            put(Telephony.Sms.SERVICE_CENTER, first.serviceCenterAddress)
            put(Telephony.Sms.READ, 0)
            put(Telephony.Sms.SEEN, 0)
            put(Telephony.Sms.TYPE, Telephony.Sms.MESSAGE_TYPE_INBOX)
            first.pseudoSubject?.takeIf { it.isNotEmpty() }?.let { put(Telephony.Sms.SUBJECT, it) }
        }

        try {
            context.contentResolver.insert(Telephony.Sms.Inbox.CONTENT_URI, values)
        } catch (e: Exception) {
            // A failed insert means the message is lost to the app, but throwing here would
            // just crash the broadcast — log it and let the SMSAuthGateway path carry on.
            Log.e(Constants.logTag, "Failed to persist incoming SMS to the telephony provider", e)
        }
    }
}
