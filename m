From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/2] media: i2c: hi846: Runtime PM fix and 24 MHz clock
Date: Sun, 13 Dec 2026 14:03:05 +0530
Message-Id: <20261213-aries-hi846-v1-0-77c9ee8d1cca@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VdpZq2JKRq8ili4DMYCaRFJ03fXs
 vySc34HlgyThVo4MHSz5X0LwETAsHTbTJLHYFCp0qgwk12cy4XLXMsKMdd9RmVVpBAeh6GJn6/
 WtL/t1a80nDEB3r8wRTSubwAAAA==
X-Change-ID: 20261213-aries-hi846-91146b3e8950
To: Martin Kepplinger-Novakovic <martink@posteo.de>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Martin Kepplinger <martin.kepplinger@puri.sm>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150785; l=924;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=G4lmUgwYhBEMHw1ccWOkQA3kbXcyLNbW73GXfl0qgTE=;
 b=/2RsUYdTt1t6NVr//nXrxBKAYPhdCBugX9hFF2JRHzYEZhoeVrj9GhSbIvs37siUTsMqN1Y7r
 tUQow7nrVAOAqAErSbLC4vFAQRSjSGcgpTfLsC0UP/BGZVwwEYEZ900
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OnePlus Pad clocks its Hi-846 front camera with 24 MHz, which the
driver doesn't support. Add the vendor register settings for it, after a
fix for the runtime PM error path of the control handler.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (2):
      media: i2c: hi846: Don't write controls when runtime PM fails
      media: i2c: hi846: Support a 24 MHz input clock

 drivers/media/i2c/hi846-24mhz.h | 623 ++++++++++++++++++++++++++++++++++++++++
 drivers/media/i2c/hi846.c       | 156 +++++++---
 2 files changed, 733 insertions(+), 46 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-hi846-91146b3e8950

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

