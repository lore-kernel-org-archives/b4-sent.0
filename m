From: =?utf-8?q?=C4=B0lkecan_Bozdo=C4=9Fan?= <ilkecan@protonmail.com>
Date: Sun, 27 Dec 2026 19:28:36 +0300
Subject: [PATCH 1/2] HID: input: ignore D-pad usages in System Control
 collections
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261227-hid-system-control-dpad-v1-1-018ad89630cc@protonmail.com>
References: <20261227-hid-system-control-dpad-v1-0-018ad89630cc@protonmail.com>
In-Reply-To: <20261227-hid-system-control-dpad-v1-0-018ad89630cc@protonmail.com>
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Aseda Aboagye <aaboagye@chromium.org>, Carlos Llamas <cmllamas@google.com>, 
 Terry Tritton <terry.tritton@linaro.org>, Shuah Khan <shuah@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 =?utf-8?q?=C4=B0lkecan_Bozdo=C4=9Fan?= <ilkecan@protonmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1734;
 i=ilkecan@protonmail.com; h=from:subject:message-id;
 bh=6XMotewleFfcqTXc0yG0D1CQ/80tboQHPi6LQAJOwZk=;
 b=owJ4nJvAy8zAJdZ1b9rU1REyxxhPqyUxZBva/GzluedhXSAbzSA66Ulk4vej3qmPHp9a/bRhr
 R/bnz/rkwM7SlkYxLgYZMUUWRZmVBfIGM6e2Ss/nRVmDisTyBAGLk4BmEhbFyPD4Ws5hUHq3yYe
 UTtudXbXwtNVpfNFWSXq3O99tV/JIhG4n5Hhepep9vnvM8tdLyU4h6y91h7HIrZCpn2SbqpgoFR
 5ZB0PAIxlSEM=
X-Developer-Key: i=ilkecan@protonmail.com; a=openpgp;
 fpr=76CC66062AEBDD5C34CB1797FA2693580F3C44C5
X-Endpoint-Received: by B4 Relay for ilkecan@protonmail.com/default with auth_id=2008
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some keyboards declare a range of System Control usages that includes
the D-pad. hid-input maps those usages to ABS_HAT0X and ABS_HAT0Y, which
makes udev tag the keyboard as a joystick. Games then see a controller
that does not exist. For example, one game behaves as if the analog
stick were held up [1].

QMK keyboard firmware declared such a range by default until August
2026 [2], so many keyboards are affected.

Commit 1989dada7ce0 ("HID: input: ignore System Control application
usages if not System Controls") solved this kind of problem. It stopped
working for the D-pad when commit 80818fdc068e ("HID: fix generic
desktop D-Pad controls") moved the D-pad mapping ahead of the check.

Ignore the D-pad in System Control collections again. The mapping does
not change for "Do Not Disturb" or for the D-pad in other collections.

Fixes: 80818fdc068e ("HID: fix generic desktop D-Pad controls")
Cc: stable@vger.kernel.org
Link: https://github.com/libsdl-org/SDL/issues/16372 [1]
Link: https://github.com/qmk/qmk_firmware/pull/26295 [2]
Signed-off-by: İlkecan Bozdoğan <ilkecan@protonmail.com>
---
 drivers/hid/hid-input.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/hid/hid-input.c b/drivers/hid/hid-input.c
index a4d3536c7af2..27661307e622 100644
--- a/drivers/hid/hid-input.c
+++ b/drivers/hid/hid-input.c
@@ -880,6 +880,9 @@ static void hidinput_configure_usage(struct hid_input *hidinput, struct hid_fiel
 			}
 
 			if (usage->hid <= HID_GD_LEFT) {
+				/* Not a real D-pad, see "lazy vendors" below */
+				if (field->application == HID_GD_SYSTEM_CONTROL)
+					goto ignore;
 				if (field->dpad) {
 					map_abs(field->dpad);
 					goto ignore;

-- 
2.56.1

