From: Zijie Zhao <zzjas98@gmail.com>
Date: Mon, 14 Dec 2026 20:34:39 -0600
Subject: [PATCH] leds: lp55xx: NUL-terminate the firmware before parsing it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kbug-l2421-v1-1-5f129dda9bdc@gmail.com>
X-B4-Tracking: v=1; b=H4sIAD6nIGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MT3eyk0nTdHCMTI0PdtCRTY7NUMwtTMzNTJaCGgqLUtMwKsGHRsRB
 +cWlSVmpyCcgEpdpaACvMMhBuAAAA
X-Change-ID: 20261214-kbug-l2421-fb536e685665
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>
Cc: Griffin Kroah-Hartman <griffin@kroah.com>, 
 Bryan Wu <cooloney@gmail.com>, "Milo(Woogyom) Kim" <milo.kim@ti.com>, 
 linux-leds@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797302079; l=2342;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=vZ1LzSDc1PXVYqcJ03EmIYMPSqyscCvP5+nXlC61F+E=;
 b=PUAQIPC2e94lOAkvRVZn1DsRS2G/lX5dMvLGHn9ZOnbHzVnfl/PgHRDQKlEiFoVaAygLHUUZT
 a9wW/2FqNBUD/8Kk6Q5sVJaxlNx3zMH6dwKoMsaCMYvVlKI+ps4wQvS
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lp55xx_firmware_loaded_cb() passes fw->data to
lp55xx_update_program_memory(), which parses it with sscanf(). The
firmware buffer is fw->size bytes with no terminating NUL, so parsing
the last byte of the program reads past the end of the buffer.

Parse a NUL-terminated copy of the firmware instead.

Found by a static analysis tool.

Fixes: 9ce7cb170f97 ("leds-lp5521: use generic firmware interface")
Fixes: db6eaf8388a4 ("leds-lp5523: use generic firmware interface")
Fixes: ff45262a85db ("leds: add new LP5562 LED driver")
Fixes: 33b3a561f417 ("leds: support new LP8501 device - another LP55xx common")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/leds/leds-lp55xx-common.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/leds/leds-lp55xx-common.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/drivers/leds/leds-lp55xx-common.c b/drivers/leds/leds-lp55xx-common.c
index e2c55ce5d92b..a3be76318681 100644
--- a/drivers/leds/leds-lp55xx-common.c
+++ b/drivers/leds/leds-lp55xx-common.c
@@ -244,6 +244,7 @@ void lp55xx_firmware_loaded_cb(struct lp55xx_chip *chip)
 	const struct lp55xx_device_config *cfg = chip->cfg;
 	const struct firmware *fw = chip->fw;
 	int program_length;
+	char *prog;
 
 	program_length = LP55xx_BYTES_PER_PAGE;
 	if (cfg->pages_per_engine)
@@ -259,6 +260,11 @@ void lp55xx_firmware_loaded_cb(struct lp55xx_chip *chip)
 		return;
 	}
 
+	/* The firmware data is not NUL-terminated, the parser needs a string */
+	prog = kmemdup_nul(fw->data, fw->size, GFP_KERNEL);
+	if (!prog)
+		return;
+
 	/*
 	 * Program memory sequence
 	 *  1) set engine mode to "LOAD"
@@ -266,7 +272,8 @@ void lp55xx_firmware_loaded_cb(struct lp55xx_chip *chip)
 	 */
 
 	lp55xx_load_engine(chip);
-	lp55xx_update_program_memory(chip, fw->data, fw->size);
+	lp55xx_update_program_memory(chip, prog, fw->size);
+	kfree(prog);
 }
 EXPORT_SYMBOL_GPL(lp55xx_firmware_loaded_cb);
 

---
base-commit: b59f5b4ad729d93bdee9fb7fdad39427241c7e92
change-id: 20261214-kbug-l2421-fb536e685665

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

