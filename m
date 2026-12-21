From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Subject: [PATCH v4 0/2] Add Reset GPIO to imx258
Date: Mon, 21 Dec 2026 15:00:09 +0300
Message-Id: <20261221-imx258-add-reset-gpio-patch-v4-0-9ca08107e0f5@mainlining.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNSwrCMBSF4a1Ixl5JbvpIHbkPcZAmaXtB05KUo
 kj3blpQBEWH/xl8586iC+Qi22/uLLiJIvU+RbbdMNNp3zogm5ohx4IrzIEuV8wVaGshuOhGaAf
 qYdCj6cBkUlkr86YyhiVhCK6h66ofT6k7imMfbuvZJJb16aqf7iRAQCFlVaJFXXJ+uGjyZ/Lk2
 10fWrbgE76D1W8QgUPdWCxVJRxi/hWUL1Cg+APKBJayLrKCI9ZCfYDzPD8Alv+0mG0BAAA=
X-Change-ID: 20260825-imx258-add-reset-gpio-patch-c438dd35f9cc
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Ondrej Jirman <megi@xff.cz>, linux-media@vger.kernel.org, 
 phone-devel@vger.kernel.org, Muzaffer Kadir <muzafferkadir@mainlining.org>, 
 Rudraksha Gupta <guptarud@gmail.com>, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797854982; l=1523;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=9BWzexv5cB6lxqV9nLVVHpOkMY48G6puYgDRc1VAU5U=;
 b=PtnP2Qi1uRf+HEBH6HGNTzqC/0prV5CkTSEi/CkU4BVq0YZg1oP77AbnJ+TUs1U3eeYNNnxG+
 rKfZjy77eLaBPusau2p5EBvZzWT/VNN4Nompu5EarD1EUEQwbYrhtd7
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

I have a device that is not upstreamed yet (General Mobile Shamrock)
whose camera needs reset gpio to probe, it is documented in
dt-bindings but not implemented in driver.
With adding it rear camera on the device probes correctly.

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
Changes in v4:
- Fix order of power down.
- Link to v3: https://patch.msgid.link/20261219-imx258-add-reset-gpio-patch-v3-0-73b646022b18@mainlining.org

Changes in v3:
- Tried to improve the commit messages.
- Fixed indention of a line in second patch to fix warning in strict
  checkpatch.
- Rebased to next-20261218.
- Link to v2: https://lore.kernel.org/r/20260829-imx258-add-reset-gpio-patch-v2-0-bfd27891e225@mainlining.org

Changes in v2:
- Moved error handling in power on to gotos as Sakari Ailus requested
- Use fsleep instead of usleep_range as Sakari Ailus requested
- Separated delay after enable and reset gpio patches as Sakari
  Ailus requested
- Link to v1: https://lore.kernel.org/r/20260828-imx258-add-reset-gpio-patch-v1-1-633972d2a700@mainlining.org

---
Muzaffer Kadir (2):
      media: i2c: imx258: Add wait after enabling
      media: i2c: imx258: Add reset-gpio support

 drivers/media/i2c/imx258.c | 25 ++++++++++++++++++++++++-
 1 file changed, 24 insertions(+), 1 deletion(-)
---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20260825-imx258-add-reset-gpio-patch-c438dd35f9cc

Best regards,
--  
Muzaffer Kadir <muzafferkadir@mainlining.org>

