From: Igor Velkov <iav@iav.lv>
Subject: [PATCH 0/2] rtc: interface: keep alarmtimer from sleeping through
 a minute alarm
Date: Tue, 01 Dec 2026 22:18:39 +0000
Message-Id: <20261201-b4-rtc-timer-round-down-v1-0-4ac60b362a54@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAL9HD2sC/x3MPQ6DMAxA4asgz1jChqLSqyAGmrjUA0nl8FMJc
 Xcixm9474AkppLgVRxgsmnSGDKoLMB9xzAJqs8GrrglrgjfDdricNFZDC2uwaOPe0Cm5kFPlnp
 0HeT6Z/LR/33uh/O8AIN4SxZpAAAA
To: Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 John Stultz <jstultz@google.com>, Thomas Gleixner <tglx@kernel.org>
Cc: Stephen Boyd <sboyd@kernel.org>, Miroslav Lichvar <mlichvar@redhat.com>, 
 linux-rtc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1776; i=iav@iav.lv;
 h=from:subject:message-id; bh=KDjeuqau/b7CBU//e5WJY+cWqSzuPbYJkmcKMocXdW8=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNn87gcqZoXo/L14/kXxd1ujeVO5WJnu2W4xX8Z9a0pk+
 dRJsxlOd5SyMIhxMciKKbJMOKRxK2PJ1b/+HuYPYOawMoEMYeDiFICJZFxlZDi67dC0G/seRC/r
 sYra+u3pThMlj8D5Svlv3Qpi+69XXhFgZOh6fDyncP5Ss+WlyT9nJnw4b9Onzqc1aeu86noho/5
 iOWYA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On an RTC with minute alarm resolution, the alarm wakes the system up to
59 seconds before the timer is due. Suspending again for the rest of the
interval, as autosleep does, then loses the timer: alarmtimer_suspend()
programs the same minute, the alarm registers keep their value, and the
RTC raises no new alarm.

Patch 1 lets rtc_timer_start() return -ETIME for an expiry that has
already passed, so that alarmtimer_suspend() rejects the suspend as it
means to. Patch 2 rounds the expiry down to the minute, as rtc_set_alarm()
does, so that an expiry in the current minute counts as passed.

This follows Alexandre's reply to Arun's patch for the rtc_set_alarm()
path [1]: never round up, and let the caller handle the error.
alarmtimer_suspend() already handles it, but never got it.

Tested on an ODROID-HC4 with a PCF8563, s2idle, v7.4-rc5, with meson-vrtc
left out so that alarmtimer uses the PCF8563:
- minute alarm wakes early, system goes back to sleep at once: before,
  no wakeup and the timer 105 s late; after, the second suspend is
  rejected and the timer fires on time
- timer in the current minute: suspend rejected, timer on time
- timer in a later minute: wakes at the start of that minute, as before

[1] https://lore.kernel.org/r/20261110-rtc-minute-alarm-v1-1-be9d7c5227a1@gmail.com

---
Igor Velkov (2):
      rtc: interface: let rtc_timer_start() fail for an expired timer
      rtc: interface: round timer alarms down to the minute

 drivers/rtc/interface.c | 38 +++++++++++++++++++++++++++++++++-----
 1 file changed, 33 insertions(+), 5 deletions(-)
---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261201-b4-rtc-timer-round-down-2145182e3ac9

Best regards,
-- 
Igor Velkov <iav@iav.lv>

