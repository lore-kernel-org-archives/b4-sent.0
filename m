From: Igor Velkov <iav@iav.lv>
Subject: [PATCH 0/2] gpio: mvebu: allow two PWM lines on one GPIO bank
Date: Wed, 23 Dec 2026 22:21:16 +0000
Message-Id: <20261223-mvebu-two-pwm-per-bank-v1-0-27da9b9166b0@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNj3dyy1KRS3ZLyfN2C8lzdgtQi3aTEvGzd1JQUEwujJHMz07REJaD
 mgqLUtMwKsMHRsbW1AKlz0qxoAAAA
X-Change-ID: 20261223-mvebu-two-pwm-per-bank-edd482b765fa
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <ukleinek@kernel.org>
Cc: linux-gpio@vger.kernel.org, linux-pwm@vger.kernel.org, 
 Rosen Penev <rosenp@gmail.com>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1917; i=iav@iav.lv;
 h=from:subject:message-id; bh=1jZmjFQR5WUFFtd+h0f+PB9FRfHkl69gOP90U7QeLPY=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNk6nsujlyziOOKx73KtanNM/JtFqZNTOxlip39xMTR1y
 2c7FBTXUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACZiWcnwv2iPTHzNfhlrq9mT
 Hsxym8T64KtV7akQs9iFwmxV0dkTNjL8r9Q3jtyyTvXs7rh5uYX+W5kWb3tzuKq27/V2lTOZFsq
 tTAA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Armada 370, XP and 38x two blink counters serve all GPIO lines, but
the driver ties one counter to each of the first two GPIO banks and
allows one PWM per bank. The Kobol Helios4 has both fans on gpio1 (lines
9 and 23), so its second fan does not probe:

  pwm-fan j17-pwm: error -EBUSY: Could not get PWM

Patch 1 moves the counter state out of the PWM chip state, with no
functional change.

Patch 2 lets each of the two banks use both counters, so one bank can
drive two PWM lines with independent period and duty cycle. The binding
does not change: a bank finds the other counter through the "pwm"
resource of the node behind the other gpio alias.

Armada 7K/8K stays at one PWM per bank. Each CP110 there has its own
pair of counters in its system controller, so the SoC-wide pool used
here does not fit, and I have no such board to test on.

The series is based on gpio/for-current. It builds on fixes that
gpio/for-next does not have yet:

  5576f17a4cca ("gpio: mvebu: don't request the PWM GPIO under a spinlock")
  7808026a0a3e ("gpio: mvebu: report the PWM line's own enable bit")

Tested on a Helios4 with two fans, on 7.3.11 with these patches:
independent duty cycles and fan speeds, -EBUSY for a third request, both
bind orders and s2idle, with no lockdep reports. The check for a missing
counter in .get_state() was added after that run; Helios4 does not hit
it. Armada 370, XP and 7K/8K are compile-tested only.

---
Igor Velkov (2):
      gpio: mvebu: move the blink counter state into its own structure
      gpio: mvebu: allow two PWM lines on one GPIO bank

 drivers/gpio/gpio-mvebu.c | 294 +++++++++++++++++++++++++++++++++++++---------
 1 file changed, 241 insertions(+), 53 deletions(-)
---
base-commit: 27791b886049fc664dc2cb1cd517807f0895450b
change-id: 20261223-mvebu-two-pwm-per-bank-edd482b765fa

Best regards,
-- 
Igor Velkov <iav@iav.lv>

