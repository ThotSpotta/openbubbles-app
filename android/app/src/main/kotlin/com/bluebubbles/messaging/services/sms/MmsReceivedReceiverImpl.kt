package com.bluebubbles.messaging.services.sms

import android.content.Context
import android.net.Uri
import android.util.Log
import com.bluebubbles.messaging.Constants
import com.klinker.android.send_message.MmsReceivedReceiver

/**
 * Notified once android-smsmms has downloaded an incoming MMS and written it to the
 * telephony provider. That provider write is what telephony_plus' SMSObserver picks up,
 * so there is nothing to forward from here — this exists to complete the library's flow
 * and to surface download errors in the log.
 */
class MmsReceivedReceiverImpl : MmsReceivedReceiver() {
    override fun onMessageReceived(context: Context, messageUri: Uri) {
        Log.d(Constants.logTag, "MMS received and saved to $messageUri")
    }

    override fun onError(context: Context, error: String) {
        Log.e(Constants.logTag, "Failed to receive MMS: $error")
    }
}
