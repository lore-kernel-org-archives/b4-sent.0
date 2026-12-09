From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH 0/2] drm/panel: Add Renesas R63350 MIPI-DSI panel driver
Date: Wed, 09 Dec 2026 16:54:39 +0100
Message-Id: <20261209-renesas-r63350-panel-v1-0-7b15fc57c50d@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxA0auQrm1SOgGDVzEuhqFgCRlJq8aEc
 HdGXb7F/xu4mIrDpdrA5K2uj1xQnypI95gnQR2KgYnbmqlDkyweHa0NoSFcY5YFibpA6Tz0HBh
 KupqM+vltr7e//dXPkp7fF+z7AUb3YrR4AAAA
X-Change-ID: 20261209-renesas-r63350-panel-00930c7db232
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796831680; l=1324;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=iKjnSKxs/snN56SuVtlhp+cKpOsXVTk00W35ReBj07k=;
 b=MVqbbWuouE0H/4ELryerud/04ex1OapjFjNHbymIGX0jXN78QHZioejmd4iDCTRQbSNo2fOgL
 Snbugq5trLGBADgszkg4eFDVueM0M/J7rigELXSVAtCDMVzjLM7Ru0v
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for panels based on the Renesas R63350
MIPI-DSI LCD DDIC, starting with the 1080x1920 Tianma panel found
in the Motorola Moto G5S (motorola,montana-r63350-tianma).

- dt-bindings: display: panel: Add Renesas R63350-based panels
- drm/panel: Add Renesas R63350 MIPI-DSI panel driver

The panel initialization sequence is based on vendor device tree
data for this panel. The initialization sequence, timings, and DSI
configuration were hardware-tested on a Motorola Moto G5S
(XT1793, MSM8937) and validated with dt_binding_check and W=1.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Devon Openheim (2):
      dt-bindings: display: panel: Add Renesas R63350-based panels
      drm/panel: Add Renesas R63350 MIPI-DSI panel driver

 .../bindings/display/panel/renesas,r63350.yaml     |  73 ++++++
 MAINTAINERS                                        |   6 +
 drivers/gpu/drm/panel/Kconfig                      |  13 ++
 drivers/gpu/drm/panel/Makefile                     |   1 +
 drivers/gpu/drm/panel/panel-renesas-r63350.c       | 255 +++++++++++++++++++++
 5 files changed, 348 insertions(+)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261209-renesas-r63350-panel-00930c7db232

Best regards,
--  
Devon Openheim <devopenm@proton.me>

