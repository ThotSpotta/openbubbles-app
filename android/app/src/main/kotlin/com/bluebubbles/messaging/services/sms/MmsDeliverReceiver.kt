package com.bluebubbles.messaging.services.sms

import com.android.mms.transaction.PushReceiver

/**
 * Receives WAP_PUSH_DELIVER, which is only broadcast to the default SMS app.
 *
 * [PushReceiver] (from the bundled android-smsmms library) does the real work: it parses the
 * WAP push, downloads the MMS from the MMSC, and writes the result into the telephony
 * provider. [MmsReceivedReceiverImpl] is notified once that completes.
 */
class MmsDeliverReceiver : PushReceiver()
