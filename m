From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Tue, 22 Dec 2026 20:05:15 +0100
Subject: [PATCH v2 1/2] usb: typec: mux: ps883x: Don't reset a retimer
 configured by firmware
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ps883x_probe_cleanup-v2-1-170db63202e2@oldschoolsolutions.biz>
References: <20261222-ps883x_probe_cleanup-v2-0-170db63202e2@oldschoolsolutions.biz>
In-Reply-To: <20261222-ps883x_probe_cleanup-v2-0-170db63202e2@oldschoolsolutions.biz>
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Cc: linux-usb@vger.kernel.org, 
 =?utf-8?q?Ram=C3=B3n_Jes=C3=BAs_Miranda_Hern=C3=A1ndez?= <ramonjesusmiranda@gmail.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797966324; l=3439;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=zaZJbKPkGBPl0ZfWiO1uMEKuBWxX/ntq6XWoRhPUhUA=;
 b=Z6r/6WufkKvus8UWvfkQZEZEsnkM/pgdpcEEzWhPKNnuPTROKkcB3cupFBS68khrbWo+KhpYv
 8yLiTnmK8FDBz2IJd5+DPyN63R1wLgnRsBQzYbvRRCgV6/IGg1yUM7I
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ps883x_retimer_probe() checks CONN_STATUS_0_CONNECTION_PRESENT and skips
the reset sequence when the firmware has already configured the retimer,
for example for a USB device the system was booted from. However, since
commit b38fa168a848 ("usb: typec: mux: ps883x: Power the retimer off
when not in use"), ps883x_reset() is called unconditionally right after
that check, which asserts reset and disables the supplies even for a
retimer that was deliberately left alone.

If the driver is built as a module and loaded after the root filesystem
is mounted from a USB device on a Type-C port, this drops the link.

Only put the retimer in reset at the end of probe when it was not
already configured. A configured retimer stays powered with in_reset
left false, and its orientation is initialized from CONN_STATUS_0.

Some firmware leaves CONN_STATUS_0_CONNECTION_PRESENT set on ports with
nothing attached. For such a port, the Type-C controller only reports
TYPEC_ORIENTATION_NONE and no mode switch event follows, so the retimer
would stay powered until something is plugged in. Put the retimer in
reset when the orientation changes to TYPEC_ORIENTATION_NONE.

Fixes: b38fa168a848 ("usb: typec: mux: ps883x: Power the retimer off when not in use")
Reported-by: Ramon Jesus Miranda <ramonjesusmiranda@gmail.com>
Closes: https://lore.kernel.org/all/CAP08=V11seSLaG6fNcVEXyCyFJzpcijuj9pz_r-SMskww4334A@mail.gmail.com/
Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 drivers/usb/typec/mux/ps883x.c | 23 ++++++++++++++++++++---
 1 file changed, 20 insertions(+), 3 deletions(-)

diff --git a/drivers/usb/typec/mux/ps883x.c b/drivers/usb/typec/mux/ps883x.c
index 988c7a6b259ef..7557905de7fa6 100644
--- a/drivers/usb/typec/mux/ps883x.c
+++ b/drivers/usb/typec/mux/ps883x.c
@@ -359,6 +359,16 @@ static int ps883x_sw_set(struct typec_switch_dev *sw,
 		if (retimer->in_reset)
 			return 0;
 
+		/*
+		 * Nothing is connected. This also powers off a retimer the
+		 * firmware left configured for an empty port, as no mode
+		 * switch event follows in that case.
+		 */
+		if (orientation == TYPEC_ORIENTATION_NONE) {
+			ps883x_reset(retimer);
+			return 0;
+		}
+
 		ret = regmap_assign_bits(retimer->regmap, REG_USB_PORT_CONN_STATUS_0,
 					 CONN_STATUS_0_ORIENTATION_REVERSED,
 					 orientation == TYPEC_ORIENTATION_REVERSE);
@@ -503,6 +513,13 @@ static int ps883x_retimer_probe(struct i2c_client *client)
 	if (regmap_test_bits(retimer->regmap, REG_USB_PORT_CONN_STATUS_0,
 			     CONN_STATUS_0_CONNECTION_PRESENT) == 1) {
 		gpiod_direction_output(retimer->reset_gpio, 0);
+
+		/* Track the orientation the firmware configured */
+		if (regmap_test_bits(retimer->regmap, REG_USB_PORT_CONN_STATUS_0,
+				     CONN_STATUS_0_ORIENTATION_REVERSED) == 1)
+			retimer->orientation = TYPEC_ORIENTATION_REVERSE;
+		else
+			retimer->orientation = TYPEC_ORIENTATION_NORMAL;
 	} else {
 		gpiod_direction_output(retimer->reset_gpio, 1);
 
@@ -517,10 +534,10 @@ static int ps883x_retimer_probe(struct i2c_client *client)
 				ret = -EIO;
 			goto err_clk_disable;
 		}
-	}
 
-	/* Keep the retimer in reset until a Type-C notification comes */
-	ps883x_reset(retimer);
+		/* Keep the retimer in reset until a Type-C notification comes */
+		ps883x_reset(retimer);
+	}
 
 	sw_desc.drvdata = retimer;
 	sw_desc.fwnode = dev_fwnode(dev);

-- 
2.53.0

