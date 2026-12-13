From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Sun, 13 Dec 2026 17:05:59 +0100
Subject: [PATCH 1/2] usb: typec: mux: ps883x: Don't reset a retimer
 configured by firmware
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-ps883x_probe_cleanup-v1-1-83df7f615fa8@oldschoolsolutions.biz>
References: <20261213-ps883x_probe_cleanup-v1-0-83df7f615fa8@oldschoolsolutions.biz>
In-Reply-To: <20261213-ps883x_probe_cleanup-v1-0-83df7f615fa8@oldschoolsolutions.biz>
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Cc: linux-usb@vger.kernel.org, 
 =?utf-8?q?Ram=C3=B3n_Jes=C3=BAs_Miranda_Hern=C3=A1ndez?= <ramonjesusmiranda@gmail.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797177974; l=1961;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=A9NgiILf5/C1T2vj68kMfaiscfjeMDIAbKr/eYUdZ+M=;
 b=tkG0e+bqPAViW14d93njHZpux2LQH1I+JgK+sVGb1iG57w+0KL/cSATnNwcnCV+5KP1knKQOl
 xm0e7A3tVS2BnD2QHaVbD4VqWS4aQz0xguw5Z0NniQ11w9ZqJ28qY2t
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
left false (it is zero-initialized). The Type-C controller replays the
current port state once it can acquire the retimer, so the first
notification then either updates the configuration in place or, for a
disconnected port, powers the retimer off as before.

Fixes: b38fa168a848 ("usb: typec: mux: ps883x: Power the retimer off when not in use")
Tested-by: Ramon Jesus Miranda <ramonjesusmiranda@gmail.com>
Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 drivers/usb/typec/mux/ps883x.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/usb/typec/mux/ps883x.c b/drivers/usb/typec/mux/ps883x.c
index 66072a08d3bde..5c5ab3b26b80c 100644
--- a/drivers/usb/typec/mux/ps883x.c
+++ b/drivers/usb/typec/mux/ps883x.c
@@ -497,10 +497,10 @@ static int ps883x_retimer_probe(struct i2c_client *client)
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

