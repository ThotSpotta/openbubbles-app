import 'dart:async';

import 'package:bluebubbles/database/models.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:bluebubbles/utils/logger/logger.dart';
import 'package:get/get.dart';
import 'package:telephony_plus/telephony_plus.dart';
import 'package:telephony_plus/src/models/message_impl.dart' as telephony;
import 'package:telephony_plus/src/models/thread.dart' as telephony;
import 'package:tuple/tuple.dart';
import 'package:universal_io/io.dart';

LocalSmsService localSms =
    Get.isRegistered<LocalSmsService>() ? Get.find<LocalSmsService>() : Get.put(LocalSmsService());

/// Owns the one-time import of conversations that already exist in Android's SMS provider.
///
/// Messages arriving after local SMS is switched on come in through telephony_plus'
/// SMSObserver and [Chat.deliverSMS]. That path only ever sees new provider rows, so
/// without this import the user would enable local SMS and find every conversation empty.
class LocalSmsService extends GetxService {
  /// Threads imported so far out of the total, or null when no import is running.
  final Rxn<Tuple2<int, int>> importProgress = Rxn<Tuple2<int, int>>();

  bool get isImporting => importProgress.value != null;

  /// Imports the conversations the system SMS provider already knows about.
  ///
  /// Safe to run more than once — messages are keyed off their provider row, so anything
  /// already stored is skipped. MMS attachments are not imported: their bytes live in files
  /// the provider only hands to the app that owns them, so historical MMS come in as their
  /// text parts. Newly received MMS still carry their attachments.
  Future<void> importExistingThreads({int? messagesPerThread}) async {
    if (!Platform.isAndroid) return;
    if (isImporting) return;

    try {
      final threads = await TelephonyPlus().queryThreads();
      importProgress.value = Tuple2(0, threads.length);
      Logger.info("Importing ${threads.length} SMS threads", tag: "LocalSms");

      for (int i = 0; i < threads.length; i++) {
        try {
          await _importThread(threads[i], limit: messagesPerThread);
        } catch (e, s) {
          Logger.error("Failed to import SMS thread ${threads[i].id}", error: e, trace: s);
        }
        importProgress.value = Tuple2(i + 1, threads.length);
      }

      ss.settings.localSmsBackfilled.value = true;
      await ss.saveSettings();
      Logger.info("Finished importing SMS threads", tag: "LocalSms");
    } finally {
      importProgress.value = null;
    }
  }

  Future<void> _importThread(telephony.Thread thread, {int? limit}) async {
    final addresses = thread.recipients.map((e) => e.address).where((e) => e.isNotEmpty).toList();
    if (addresses.isEmpty) return;

    final chat = await Chat.getChatForTel(thread.id, addresses);

    var rows = await TelephonyPlus().queryMessages(threadId: thread.id, getMmsData: true);
    // Newest first, so that a limit keeps the most recent history rather than the oldest.
    rows.sort((a, b) => (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)));
    if (limit != null && rows.length > limit) {
      rows = rows.sublist(0, limit);
    }

    final messages = <Message>[];
    for (final row in rows) {
      final converted = _convert(row);
      if (converted != null) messages.add(converted);
    }
    if (messages.isEmpty) return;

    // bulkSaveNewMessages skips guids that already exist and updates the chat's last message.
    messages.sort((a, b) => a.dateCreated!.compareTo(b.dateCreated!));
    await Message.bulkSaveNewMessages(chat, messages);
  }

  /// Turns a provider row into a [Message], or null when there's nothing worth storing.
  Message? _convert(telephony.Message row) {
    final fromMe = row.type == telephony.MessageType.sent ||
        row.type == telephony.MessageType.outbox ||
        row.type == telephony.MessageType.queued;

    final String? text;
    if (row is SmsMessage) {
      text = row.body;
    } else if (row is MmsMessage) {
      text = row.data.map((e) => e.text).where((e) => e != null && e.trim().isNotEmpty).join("\n");
    } else {
      return null;
    }
    if (text == null || text.trim().isEmpty) return null;

    // bulkSaveNewMessages re-resolves the handle from handleId against Handle.originalROWID,
    // so an incoming message needs a persisted handle to point at.
    int handleId = 0;
    final address = row.address;
    if (!fromMe && address != null && address.isNotEmpty) {
      var handle = Handle.findOne(addressAndService: Tuple2(address, "iMessage"));
      if (handle == null) {
        handle = Handle(address: address);
        handle.save();
      }
      if (handle.originalROWID == null) {
        handle.originalROWID = handle.id!;
        handle.save();
      }
      handleId = handle.originalROWID!;
    }

    return Message(
      // Provider ids are only unique within their own table, so keep SMS and MMS apart.
      guid: "sms-import-${row is MmsMessage ? "mms" : "sms"}-${row.id}",
      text: text,
      threadOriginatorPart: "0:0:0",
      dateCreated: row.date ?? DateTime.now(),
      dateDelivered: fromMe ? (row.dateSent ?? row.date) : null,
      hasAttachments: false,
      isFromMe: fromMe,
      handleId: handleId,
      hasDdResults: true,
      // Sent over the SIM long before we got here; never re-send it.
      hasBeenForwarded: true,
      attributedBody: [
        AttributedBody(
          string: text,
          runs: [Run(range: [0, text.length], attributes: Attributes(messagePart: 0))],
        )
      ],
    );
  }
}
