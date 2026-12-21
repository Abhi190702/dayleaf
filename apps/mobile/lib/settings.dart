part of 'main.dart';

extension _Settings on _App {
  Future<bool> verifyDevice() async {
    authenticating = true;
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: 'Unlock your Dayleaf profile',
      );
    } catch (_) {
      toast('Device authentication unavailable. Set a screen lock first.');
      return false;
    } finally {
      authenticating = false;
    }
  }

  Future<void> unlock() async {
    if (await verifyDevice()) {
      locked = false;
      redraw();
    }
  }

  Future<void> alarms() async {
    if (widget.fixture != null) return;
    final times = <String>{};
    if (data['remind'] == true) {
      times.addAll(reminderTimes(j));
    }
    final owner = j0;
    String? failure;
    try {
      final ok = await device.invokeMethod<bool>('reminders', times.toList());
      if (ok != true && data['remind'] == true) {
        failure = 'Reminders disabled in Android settings.';
      }
    } catch (_) {
      failure = 'Reminders pending. Reopen Dayleaf to retry.';
    }
    if (owner == j0 && alarmIssue != failure) {
      alarmIssue = failure;
      redraw();
    }
  }

  Future<void> exportData({bool csv = false, bool importing = false}) async {
    try {
      if (csv) {
        if (!await confirm(
          'Export unencrypted check-ins?',
          'The file includes dates, categories and comfort ratings. Anyone with the file can read it.',
        )) {
          return;
        }
        String safe(dynamic value) =>
            '"${value == null ? "" : "'${value.toString().replaceAll('"', '""')}"}"';
        final text = [
          'day,area,comfort',
          for (final l in j.logs)
            [l['date'], l['dept'], l['comfort']].map(safe).join(','),
        ].join('\r\n');
        await FilePicker.saveFile(
          fileName: 'Dayleaf-${j.today}.csv',
          bytes: Uint8List.fromList(utf8.encode(text)),
        );
        return;
      }
      final pw = await askText(
        importing ? 'Unlock backup' : 'Set backup password',
        secret: true,
        helper:
            'Use at least 10 characters. Lost passwords cannot be recovered.',
      );
      if (pw == null) return;
      if (pw.length < 10) {
        toast('Use at least 10 characters.');
        return;
      }
      if (importing) {
        final file = await FilePicker.pickFile();
        if (file == null) return;
        final decoded = await restore(await file.readAsBytes(), pw);
        final restored = Journal(decoded);
        if (await confirm(
          'Replace this profile?',
          '${restored.products.length} products, ${restored.plans.length} plans and ${restored.logs.length} entries. Existing local data will be replaced. Back up first.',
          yes: 'Restore',
        )) {
          stop();
          decoded['lock'] = data['lock'];
          decoded['remind'] = false;
          await vault!.save(decoded);
          j.data = decoded;
          temporary = null;
          composer.clear();
          using.clear();
          localAccess.clear();
          pendingWeek = null;
          await localQwen.release().catchError((_) {});
          tab = 0;
          dept = null;
          period = '';
          filter = 'All';
          await alarms();
          back();
          redraw();
          toast('Backup restored.');
        }
      } else {
        final media = await confirm(
          'Include private photos?',
          'Cancel to back up without images.',
          yes: 'Include',
        );
        final bytes = await backup(data, pw, media: media);
        final saved = await FilePicker.saveFile(
          fileName: 'Dayleaf-${j.today}.dayleaf',
          bytes: bytes,
        );
        if (saved != null) toast('Encrypted backup saved.');
      }
    } catch (_) {
      toast(
        importing
            ? 'Check password, file and format. Restore failed.'
            : 'Export failed. Check storage and try again.',
      );
    }
  }

  Future<void> reauthenticate({bool delete = false}) async {
    try {
      final user = await GoogleSignIn.instance.authenticate();
      final current = FirebaseAuth.instance.currentUser!;
      await current.reauthenticateWithCredential(
        GoogleAuthProvider.credential(idToken: user.authentication.idToken),
      );
      if (delete) {
        await disconnect();
        await current.delete();
        await leave(erase: true);
      } else {
        toast('Google identity confirmed.');
      }
    } catch (_) {
      toast('Could not verify the same Google identity. Try again.');
    }
  }

  Future<void> settings() => page(
    'Your profile',
    (update) => [
      Text(
        p['name'] ?? (uid == 'guest' ? 'On this phone' : 'Google profile'),
        style: t.textTheme.headlineLarge,
      ),
      caption(
        'Saved on this phone · ${uid == "guest" ? "Local guest" : "Google sign-in"}\nGoogle sign-in does not synchronise care records.',
      ),
      tile(
        'Edit profile',
        'Care areas, goals, schedule and priorities',
        Icons.tune,
        editProfile,
      ),
      if (uid == 'guest')
        tile(
          'Continue with Google',
          'Keep or separate these records',
          Icons.account_circle_outlined,
          () => login(link: true),
        )
      else
        tile(
          'Reauthenticate',
          'Confirm your Google identity',
          Icons.verified_user_outlined,
          reauthenticate,
        ),
      options(data, 'theme', 'Appearance', ['Light', 'Dark', 'System'], save),
      SwitchListTile(
        title: const Text('Device lock'),
        subtitle: const Text('Require phone unlock on return'),
        value: data['lock'] == true,
        onChanged: (v) async {
          if (await verifyDevice()) {
            data['lock'] = v;
            save();
          }
        },
      ),
      SwitchListTile(
        title: const Text('Routine reminders'),
        subtitle: const Text(
          'Private alerts between 07:00 and 22:00. Android may delay delivery.',
        ),
        value: data['remind'] == true,
        onChanged: (v) async {
          if (v && await device.invokeMethod<bool>('permission') != true) {
            toast('Notifications denied. Enable them in Android settings.');
            return;
          }
          data['remind'] = v;
          save();
          await alarms();
        },
      ),
      if (data['remind'] == true) ...[
        options(
          data,
          'alerts',
          'Also remind me about',
          [
            'Check-in',
            'Refill & expiry',
            if (j.enabled.contains('Food')) 'Meals',
            if (j.enabled.contains('Water')) 'Hydration',
          ],
          () {
            save();
            alarms();
          },
          multi: true,
        ),
        caption(
          'Quiet hours 22:00–07:00. Dayleaf refreshes the next four weeks on open.',
        ),
      ],
      if (data['remind'] == true)
        for (final s in periods)
          tile(
            s,
            '${data["hour$s"] ?? [8, 13, 20][periods.indexOf(s)]}:00',
            Icons.schedule,
            () async {
              final hour = int.tryParse(
                await askText('Hour from 7 to 21') ?? '',
              );
              if (hour != null && hour >= 7 && hour <= 21) {
                data['hour$s'] = '$hour';
                save();
                await alarms();
              } else {
                toast('Choose a whole hour from 7 to 21.');
              }
            },
          ),
      heading('Data & privacy'),
      caption(
        'Uninstalling removes local records. Save a backup first. Anyone using this phone can open an unlocked guest profile.',
      ),
      tile(
        'Save encrypted backup',
        'Profiles, routines, logs, chats and optional photos',
        Icons.lock_outline,
        exportData,
      ),
      tile(
        'Restore a backup',
        'Preview before replacing this profile',
        Icons.restore,
        () => exportData(importing: true),
      ),
      tile(
        'Export check-ins',
        'Unencrypted CSV',
        Icons.file_download_outlined,
        () => exportData(csv: true),
      ),
      tile(
        'AI connections',
        'Consent, access and diagnostics',
        Icons.hub_outlined,
        connections,
      ),
      tile(
        'Switch profile or sign out',
        'Records stay on this phone',
        Icons.logout,
        () => leave(),
      ),
      button('Delete local data', () async {
        if (await confirm(
          'Delete this local profile?',
          'Removes its encrypted records, photos, local AI access and reminders. Account identity, operator usage, provider logs and external backups remain.',
          yes: 'Delete',
        )) {
          await disconnect();
          await leave(erase: true);
        }
      }, secondary: true),
      if (uid != 'guest')
        button('Delete Dayleaf account', () async {
          if (await confirm(
            'Delete your Dayleaf identity?',
            'Removes Firebase sign-in and this local profile. Google and ChatGPT accounts, other devices, provider logs, operator quotas and backup files remain. Verify with Google to continue.',
            yes: 'Verify & delete',
          )) {
            await reauthenticate(delete: true);
          }
        }, secondary: true),
      button(
        'Licences',
        () => showLicensePage(
          context: nav.currentContext!,
          applicationName: 'Dayleaf',
        ),
        secondary: true,
      ),
    ],
  );
}
