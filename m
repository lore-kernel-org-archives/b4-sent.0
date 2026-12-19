From: Suyuan Wang <shyckless@gmail.com>
Date: Sat, 19 Dec 2026 11:08:08 +0000
Subject: [PATCH v4] pwm: Don't read the chip after dropping the reference
 in __pwm_put()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-pwm-v4-1-b4b691da5f67@gmail.com>
X-B4-Tracking: v=1; b=H4sIAJdlJmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyTHQUlJIzE
 vPSU3UzU4B8JSMDIzNDI0NL3YLyXN1U40Sz1CTLREtTkyQloMqCotS0zAqwKdGxEH5xaVJWanI
 JSKtSbS0ASh1kiWcAAAA=
X-Change-ID: 20261219-pwm-e3a6eb9a954b
To: ukleinek@kernel.org, m.wilczynski@samsung.com
Cc: linux-kernel@vger.kernel.org, linux-pwm@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797678487; l=3858;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=I+GerU21ksTKGbbdAvkI+VvSgGIuimmnFHopdaR7Zi4=;
 b=UoRtj2O83XtpmynAhdnWWaavjpub8IVCRuqgdGBnOKVhMk+p0k1k7NClNXGBKbFt3wNJW0F1D
 soYr8icEcRqDnPWkevieeSAuLZuhfkP5nTalTrBdmIVSJ7jvtWiXi0N
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

__pwm_put() drops the chip reference the consumer took and then reads the
chip to drop the module reference:

	put_device(&chip->dev);
	module_put(chip->owner);

If that put_device() drops the last reference, the chip is freed and
module_put() reads freed memory.

Usually it is not the last reference. An open /dev/pwmchipX keeps the
chip device alive, and a consumer that is linked to the provider with a
managed device link is unbound before the provider puts the chip.

It can be the last one when the provider's probe fails after
devm_pwmchip_add(). A consumer can get the PWM while the provider is
still probing, for example through a pwm_lookup table; the device link
is then created in the consumer-probe state. When the provider's probe
fails, devres removes the chip and drops the provider's reference, but
the device link only becomes dormant and the consumer stays bound. When
the consumer is unbound later, its pwm_put() drops the last reference.

With a test driver that forces this order, KASAN reports:

  BUG: KASAN: slab-use-after-free in __pwm_put+0x21c/0x260
  Read of size 8 at addr ff11000004b85530 by task swapper/0/1
   __pwm_put+0x21c/0x260
   devm_pwm_release+0x23/0x40

Read chip->owner before put_device() and drop the module reference
afterwards. The module reference has to be dropped last: Rust PWM
drivers set chip->dev.release to a callback in the provider module, so
the module must stay loaded until put_device() has returned.

Found with a static analysis tool and checked by hand.

Fixes: 4c56b1434b81 ("pwm: Add a struct device to struct pwm_chip")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Changes in v4:
- Go back to the v1 code: read chip->owner into a local before
  put_device() and call module_put() after it. v2 and v3 called
  module_put() first, assuming that the chip is always released by
  pwmchip_release() in the PWM core. That is not true for Rust drivers:
  rust/kernel/pwm.rs sets chip->dev.release to a callback in the
  provider module, so the module could go away before the release
  callback runs (pointed out by the Sashiko review of v3).
- On Uwe's question on v1 whether the compiler can move the read of
  chip->owner after put_device(): it can't, as put_device() is an
  out-of-line call that may free the chip.
- Change the subject to match.

Changes in v3:
- Rewrite the commit message to describe the failed provider probe
  case and add the KASAN report. No code change.

Changes in v2:
- Call module_put() before put_device() instead of reading chip->owner
  into a local first (Uwe).

Tested again in QEMU (x86_64, KASAN) with the same test driver that
adds the chip, lets a consumer get the PWM through a pwm_lookup table,
and then fails the provider probe. With v4 there is no report.

v3: https://lore.kernel.org/linux-pwm/20261217-pwm-v3-1-7b0fd5aed642@gmail.com/
v2: https://lore.kernel.org/linux-pwm/20261119-pwm-v2-1-fe761df4f272@gmail.com/
v1: https://lore.kernel.org/linux-pwm/20261119-pwm-v1-1-adeff0cc366a@gmail.com/
---
 drivers/pwm/core.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/pwm/core.c b/drivers/pwm/core.c
index 4c6d716e5fde..8988a7dbe5b1 100644
--- a/drivers/pwm/core.c
+++ b/drivers/pwm/core.c
@@ -2020,6 +2020,7 @@ EXPORT_SYMBOL_GPL(pwm_get);
 static void __pwm_put(struct pwm_device *pwm)
 {
 	struct pwm_chip *chip = pwm->chip;
+	struct module *owner = chip->owner;
 
 	/*
 	 * Trigger a warning if a consumer called pwm_put() twice.
@@ -2038,7 +2039,7 @@ static void __pwm_put(struct pwm_device *pwm)
 
 	put_device(&chip->dev);
 
-	module_put(chip->owner);
+	module_put(owner);
 }
 
 /**



