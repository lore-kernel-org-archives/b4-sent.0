From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 17 Dec 2026 18:03:46 +0000
Subject: [PATCH v3] pwm: Drop the module reference before the chip in
 __pwm_put()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-pwm-v3-1-7b0fd5aed642@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAEkJGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nz3YLyXN3UxFSjpFRTc8OklBQloMqCotS0zAqwKdGxEH5xaVJWanI
 JSKtSbS0A54lTEWcAAAA=
X-Change-ID: 20261217-pwm-eae2be571bdd
To: ukleinek@kernel.org, m.wilczynski@samsung.com
Cc: linux-kernel@vger.kernel.org, linux-pwm@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797530625; l=3034;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=APJLrcfrQ2EaPKYaGM9sdTm43M47BjEOtujN2VSsjYg=;
 b=3uVtqkk99zJ+gtth7sB2vBWjbZoIgDoC2zLvrR5DaVDCo3KwksxjLTzezM0wtlMmCRf9Zzl5s
 ZUyeD9Y1EquC31Da0w/P6/TvJzUwR4LnHVGYDpSxTuj9u9PdnSiZNGd
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

__pwm_put() drops the chip reference the consumer took and then reads the
chip to drop the module reference:

	put_device(&chip->dev);
	module_put(chip->owner);

If that put_device() drops the last reference, pwmchip_release() frees
the chip and module_put() reads freed memory.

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

Call module_put() before put_device(). This is safe because the chip is
freed by pwmchip_release() in the PWM core, not by code in the provider
module.

Found with a static analysis tool and checked by hand.

Fixes: 4c56b1434b81 ("pwm: Add a struct device to struct pwm_chip")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Changes in v3:
- Rewrite the commit message. v2 described a provider unbind with a
  consumer still holding the PWM, which does not happen with a managed
  device link, as Uwe found. Describe the failed provider probe case
  instead and add the KASAN report. No code change.

Changes in v2:
- Call module_put() before put_device() instead of reading chip->owner
  into a local first (Uwe).

Tested in QEMU (x86_64, KASAN) on next-20261208 with a test driver
that adds the chip, lets a consumer get the PWM through a pwm_lookup
table, and then fails the provider probe. Without this patch,
unregistering the consumer gives the report above; with it there is no
report. I can send the test driver if that helps.

v2: https://lore.kernel.org/linux-pwm/20261119-pwm-v2-1-fe761df4f272@gmail.com/
v1: https://lore.kernel.org/linux-pwm/20261119-pwm-v1-1-adeff0cc366a@gmail.com/
---
 drivers/pwm/core.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/pwm/core.c b/drivers/pwm/core.c
index 4c6d716e5fde..4e8dba089261 100644
--- a/drivers/pwm/core.c
+++ b/drivers/pwm/core.c
@@ -2036,9 +2036,9 @@ static void __pwm_put(struct pwm_device *pwm)
 
 	pwm->label = NULL;
 
-	put_device(&chip->dev);
-
 	module_put(chip->owner);
+
+	put_device(&chip->dev);
 }
 
 /**



