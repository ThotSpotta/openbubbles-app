import 'dart:async';

import 'package:bluebubbles/app/layouts/settings/widgets/content/next_button.dart';
import 'package:bluebubbles/app/layouts/settings/widgets/settings_widgets.dart';
import 'package:bluebubbles/app/wrappers/stateful_boilerplate.dart';
import 'package:bluebubbles/helpers/helpers.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:telephony_plus/telephony_plus.dart';
import 'package:universal_io/io.dart';

/// Settings for texting over this device's own SIM, as opposed to relaying SMS to and from
/// the user's Apple devices (which lives in the profile panel alongside the account).
class SmsPanel extends StatefulWidget {
  @override
  State<StatefulWidget> createState() => _SmsPanelState();
}

class _SmsPanelState extends OptimizedState<SmsPanel> {
  bool isDefaultSmsApp = false;

  @override
  void initState() {
    super.initState();
    refreshDefaultSmsApp();
  }

  Future<void> refreshDefaultSmsApp() async {
    if (!Platform.isAndroid) return;
    final result = await mcs.invokeMethod("is-default-sms-app");
    if (!mounted) return;
    setState(() => isDefaultSmsApp = result == true);
  }

  Future<void> requestDefaultSmsApp() async {
    final granted = await mcs.invokeMethod("request-default-sms-app");
    if (!mounted) return;
    setState(() => isDefaultSmsApp = granted == true);
    if (granted != true) {
      showSnackbar("Not set as default", "OpenBubbles needs to be your default SMS app to send and receive texts");
    }
  }

  Future<void> setLocalSmsEnabled(bool value) async {
    if (value) {
      if (!await TelephonyPlus().requestPermissions()) {
        showSnackbar("SMS denied", "Please enable the SMS permission in settings");
        return;
      }
      if (!isDefaultSmsApp) {
        await requestDefaultSmsApp();
        if (!isDefaultSmsApp) return;
      }
    }

    ss.settings.localSmsEnabled.value = value;
    await ss.saveSettings();
    setState(() {});

    // First time on, pull in the conversations the phone already has so the list isn't empty.
    if (value && !ss.settings.localSmsBackfilled.value) {
      unawaited(localSms.importExistingThreads());
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsScaffold(
      title: "SMS",
      initialHeader: "Text Messaging",
      iosSubtitle: iosSubtitle,
      materialSubtitle: materialSubtitle,
      tileColor: tileColor,
      headerColor: headerColor,
      bodySlivers: [
        SliverList(
          delegate: SliverChildListDelegate(
            <Widget>[
              SettingsSection(
                backgroundColor: tileColor,
                children: [
                  Obx(() => SettingsSwitch(
                        onChanged: setLocalSmsEnabled,
                        initialVal: ss.settings.localSmsEnabled.value,
                        title: "Text from this device",
                        subtitle:
                            "Show SMS and MMS conversations from this phone's SIM alongside your iMessage chats",
                        backgroundColor: tileColor,
                        isThreeLine: true,
                      )),
                  const SettingsDivider(),
                  SettingsTile(
                    title: "Default SMS app",
                    subtitle: isDefaultSmsApp
                        ? "OpenBubbles is your default SMS app"
                        : "Android only delivers texts to the default SMS app. Tap to change it.",
                    isThreeLine: true,
                    backgroundColor: tileColor,
                    onTap: isDefaultSmsApp ? null : requestDefaultSmsApp,
                    trailing: Icon(
                      isDefaultSmsApp ? Icons.check_circle_outline : Icons.error_outline,
                      color: isDefaultSmsApp
                          ? context.theme.colorScheme.primary
                          : context.theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
              SettingsHeader(
                iosSubtitle: iosSubtitle,
                materialSubtitle: materialSubtitle,
                text: "Existing Conversations",
              ),
              SettingsSection(
                backgroundColor: tileColor,
                children: [
                  Obx(() {
                    final progress = localSms.importProgress.value;
                    return SettingsTile(
                      title: "Import from this phone",
                      subtitle: progress != null
                          ? "Importing ${progress.item1} of ${progress.item2} conversations..."
                          : ss.settings.localSmsBackfilled.value
                              ? "Already imported. Tap to check for conversations added since."
                              : "Bring conversations already on this phone into OpenBubbles",
                      isThreeLine: true,
                      backgroundColor: tileColor,
                      onTap: progress != null || !ss.settings.localSmsEnabled.value
                          ? null
                          : () => localSms.importExistingThreads(),
                      trailing: progress != null
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const NextButton(),
                    );
                  }),
                ],
              ),
              SettingsSubtitle(
                subtitle:
                    "\nAttachments on conversations imported from this phone aren't brought over — those messages arrive as their text. MMS received from now on keep their attachments.",
              ),
            ],
          ),
        ),
      ],
    );
  }
}
