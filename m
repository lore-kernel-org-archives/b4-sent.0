From: =?utf-8?q?=C4=B0lkecan_Bozdo=C4=9Fan?= <ilkecan@protonmail.com>
Subject: [PATCH 0/2] HID: input: stop making keyboards look like joysticks
Date: Sun, 27 Dec 2026 19:28:35 +0300
Message-Id: <20261227-hid-system-control-dpad-v1-0-018ad89630cc@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMAyA4VcZORvogkzwVcRD16Quou1oOlHG3
 n1Vj9/h/1cwKSoG526FIi81zamhP3QQJp9ugsrNQI6GnuiEkzLax6o8MeRUS34gz56Ro4/s2R3
 dSNDquUjU9+98uf5ty3iXUL872LYdLRwDXnsAAAA=
X-Change-ID: 20261227-hid-system-control-dpad-dfafdad040b2
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Aseda Aboagye <aaboagye@chromium.org>, Carlos Llamas <cmllamas@google.com>, 
 Terry Tritton <terry.tritton@linaro.org>, Shuah Khan <shuah@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 =?utf-8?q?=C4=B0lkecan_Bozdo=C4=9Fan?= <ilkecan@protonmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1471;
 i=ilkecan@protonmail.com; h=from:subject:message-id;
 bh=FzrmjoT9rIb+oJkmoEbec6IeZpUU5prOxoSkkQCEDqM=;
 b=owJ4nJvAy8zAJdZ1b9rU1REyxxhPqyUxZBva/PRVzve553n+yxPHtZxyOhkbV79SYlyQ92nT3
 2c3WF+m18R0lLIwiHExyIopsizMqC6QMZw9s1d+OivMHFYmkCEMXJwCMJHOGQx/uHcphP2f3y81
 e9sm4Uk3mkpO7Vgw2a3y1U6eBvlipWclTxh+MfGtCbFWSNY61xNw8dD81QGn7/razYl2mlyi9vx
 +1yF/FgAFBkyV
X-Developer-Key: i=ilkecan@protonmail.com; a=openpgp;
 fpr=76CC66062AEBDD5C34CB1797FA2693580F3C44C5
X-Endpoint-Received: by B4 Relay for ilkecan@protonmail.com/default with auth_id=2008
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since v6.14, keyboards whose System Control usage range includes the
D-pad get hat axes, so games can mistake them for joysticks. Stable
kernels such as v6.6.76 and v6.12.13 are affected too. Patch 1 fixes
this and patch 2 adds a test.

systemd recently added a hwdb entry that hides the problem for USB
keyboards [1]. The kernel fix also covers systems without that entry.

I ran the HID keyboard, gamepad, mouse and core selftests on v7.4 in
QEMU. The new test fails without patch 1 and passes with it. The other
results do not change.

I also replayed the full report descriptor of my Keychron Q6 Max's
System Control interface through uhid. With patch 1, the System Control
device loses the hat axes and udev no longer tags it as a joystick. I
have not run the patched kernel with the physical keyboard.

[1] https://github.com/systemd/systemd/pull/45637

Signed-off-by: İlkecan Bozdoğan <ilkecan@protonmail.com>
---
İlkecan Bozdoğan (2):
      HID: input: ignore D-pad usages in System Control collections
      selftests/hid: test the D-pad in System Control collections

 drivers/hid/hid-input.c                            |  3 ++
 tools/testing/selftests/hid/tests/test_keyboard.py | 40 ++++++++++++++++++++++
 2 files changed, 43 insertions(+)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261227-hid-system-control-dpad-dfafdad040b2

Best regards,
--  
İlkecan Bozdoğan <ilkecan@protonmail.com>

