From: =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
Date: Thu, 17 Dec 2026 12:41:40 +0100
Subject: [PATCH] media: av7110: rename SendDAC() to av7110_send_dac()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-kernel-fix-av7110-send-dac-v1-1-13cd0ca1705d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHPKI2sC/yXMQQrCMBBG4auUWTvQiWiJVxEXafKrY0uUTFuE0
 rsbdfnB461kKAqjU7NSwaKmz1whu4biPeQbWFM1udYdxUnHA0rGyFd9c1g6kZYNOXEKkcMheS/
 e7yX2VAevgpr95ufL3zb3D8Tpe6Rt+wBDkB1OfgAAAA==
X-Change-ID: 20261217-kernel-fix-av7110-send-dac-a5d9919931cb
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-media@vger.kernel.org, linux-staging@lists.linux.dev, 
 =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797507708; l=1864;
 i=thedirtypanda001@gmail.com; h=from:subject:message-id;
 bh=B1kiXU83ZrMT3mkoKUkz/CgeG8ahoKosDi0DGs1nt9A=;
 b=LdraWI5m/vfLtHy3jGyqCxMbPIW7KlxM/UtcmtnBZHu3waQu99o6YffgZvNlhGByXsSw8rlvV
 Ikh2pBuZGsEA8nM/IBVbfVhTN8vy/JcNCfi0QKF48uv5cHAZIacGmM1
X-Developer-Key: i=thedirtypanda001@gmail.com; a=ed25519;
 pk=r3RWSQDcZ1ZPSZzOZaryoWMxxfJPBDViV6zfaRNeO6Q=
X-Endpoint-Received: by B4 Relay for thedirtypanda001@gmail.com/default with auth_id=1840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Rename SendDAC() to av7110_send_dac() to follow the kernel coding style
and avoid CamelCase warnings reported by checkpatch.pl.

Signed-off-by: Jessica Höck <thedirtypanda001@gmail.com>
---
 drivers/staging/media/av7110/av7110_av.c | 4 ++--
 drivers/staging/media/av7110/av7110_hw.h | 2 +-
 2 files changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/staging/media/av7110/av7110_av.c b/drivers/staging/media/av7110/av7110_av.c
index 22f1335d371b..6840a0085581 100644
--- a/drivers/staging/media/av7110/av7110_av.c
+++ b/drivers/staging/media/av7110/av7110_av.c
@@ -304,10 +304,10 @@ int av7110_set_volume(struct av7110 *av7110, unsigned int volleft,
 			volleft = 0x3f;
 		if (volright > 0x3f)
 			volright = 0x3f;
-		err = SendDAC(av7110, 3, 0x80 + volleft);
+		err = av7110_send_dac(av7110, 3, 0x80 + volleft);
 		if (err)
 			return err;
-		return SendDAC(av7110, 4, volright);
+		return av7110_send_dac(av7110, 4, volright);
 
 	case DVB_ADAC_CRYSTAL:
 		volleft = 127 - volleft / 2;
diff --git a/drivers/staging/media/av7110/av7110_hw.h b/drivers/staging/media/av7110/av7110_hw.h
index 3afe474da871..a2706a5d3dbc 100644
--- a/drivers/staging/media/av7110/av7110_hw.h
+++ b/drivers/staging/media/av7110/av7110_hw.h
@@ -445,7 +445,7 @@ static inline void ARM_ClearIrq(struct av7110 *av7110)
  * Firmware commands
  ****************************************************************************/
 
-static inline int SendDAC(struct av7110 *av7110, u8 addr, u8 data)
+static inline int av7110_send_dac(struct av7110 *av7110, u8 addr, u8 data)
 {
 	return av7110_fw_cmd(av7110, COMTYPE_AUDIODAC, AudioDAC, 2, addr, data);
 }

---
base-commit: 75ac49dbd67ae4054bc6e9ec7174b1fa9f0372b2
change-id: 20261217-kernel-fix-av7110-send-dac-a5d9919931cb

Best regards,
--  
Jessica Höck <thedirtypanda001@gmail.com>

