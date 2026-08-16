package com.bluebubbles.messaging.services.sms

import android.app.role.RoleManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Telephony
import com.bluebubbles.messaging.Constants
import com.bluebubbles.messaging.MainActivity
import com.bluebubbles.messaging.models.MethodCallHandlerImpl
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/// Reports whether OpenBubbles currently holds the default SMS app role.
class DefaultSmsAppQuery : MethodCallHandlerImpl() {
    companion object {
        const val tag = "is-default-sms-app"

        fun isDefault(context: Context): Boolean {
            return Telephony.Sms.getDefaultSmsPackage(context) == context.packageName
        }
    }

    override fun handleMethodCall(call: MethodCall, result: MethodChannel.Result, context: Context) {
        result.success(isDefault(context))
    }
}

/**
 * Prompts the user to make OpenBubbles the default SMS app.
 *
 * API 29+ routes this through [RoleManager]; older releases use the legacy
 * ACTION_CHANGE_DEFAULT intent. Either way the answer comes back through
 * [MainActivity.onActivityResult] under [Constants.defaultSmsAppRequestCode].
 */
class RequestDefaultSmsAppHandler : MethodCallHandlerImpl() {
    companion object {
        const val tag = "request-default-sms-app"

        var savedResult: MethodChannel.Result? = null
    }

    override fun handleMethodCall(call: MethodCall, result: MethodChannel.Result, context: Context) {
        if (DefaultSmsAppQuery.isDefault(context)) {
            result.success(true)
            return
        }

        val activity = context as? MainActivity
        if (activity == null) {
            result.error("500", "Cannot request the default SMS role without an activity", null)
            return
        }

        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val roleManager = context.getSystemService(RoleManager::class.java)
            if (roleManager == null || !roleManager.isRoleAvailable(RoleManager.ROLE_SMS)) {
                result.error("501", "The SMS role is not available on this device", null)
                return
            }
            roleManager.createRequestRoleIntent(RoleManager.ROLE_SMS)
        } else {
            Intent(Telephony.Sms.Intents.ACTION_CHANGE_DEFAULT).apply {
                putExtra(Telephony.Sms.Intents.EXTRA_PACKAGE_NAME, context.packageName)
            }
        }

        // Reply to any in-flight request so a re-prompt never strands the previous Dart future.
        savedResult?.success(false)
        savedResult = result
        activity.startActivityForResult(intent, Constants.defaultSmsAppRequestCode)
    }
}
