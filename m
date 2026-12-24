From: Aaron Kling <webgeek1234@gmail.com>
Subject: [PATCH 0/5] drm/panel: himax-hx83112a: Add Retroid Pocket Duo Lite
 Top Panel
Date: Thu, 24 Dec 2026 02:47:17 -0600
Message-Id: <20261224-duolite-top-panel-v1-0-a06d7cbf8022@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MUQqEIBAG4KsM/3MDKRjlVZZ9EJ2tgVDRioXo7
 gv7HeC70aWpdHi60eTSriXDkxkIcQt5FdYET7CjnYw1C6ez7HoIH6VyDVl2Dm6KMbjRpdlgINQ
 mH/3+z9f7eX7URPlRYwAAAA==
X-Change-ID: 20261219-duolite-top-panel-a56cca505d81
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Luca Weiss <luca.weiss@fairphone.com>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798102059; l=1246;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=pXR1GzjbIUcNgMBTSY2GozZ8i8TRFRaZeJPC3cCNmlk=;
 b=YJRyHzGqDsbj/BOsOyHbMnbyGngeo8Pt26WRgVroVpG7A5UZopGpmfzHOKg4emV53ATM5Hpxb
 O32/YXXv0BVA3Nf8chTx7qfyem8EUsTGejFJXFcK1kSG3G4PtHebPb4
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the panel used in the top of the Retroid
Pocket Duo Lite and Duo Lite Plus. The biggest change here is that this
device requires the panel regulators to be powered up in sequence
instead of all at once. So this adds support for per panel power
sequencing.

The patch adding the init sequence for the new panel has three unknown
vendor commands: 0xb6, 0xc9, and 0xcf. I do not have access to the data
sheet to see what these are, thus I have not added them to the define
list.

---
Aaron Kling (5):
      dt-bindings: display: himax,hx83112a: Add Retroid Pocket Duo Lite top panel
      drm/panel: himax-hx83112a: Add panel orientation support
      drm/panel: himax-hx83112a: Modularize panel config
      drm/panel: himax-hx83112a: Support power sequencing
      drm/panel: himax-hx83112a: Add Retroid Pocket Duo Lite Top Panel

 .../bindings/display/panel/himax,hx83112a.yaml     |  11 +-
 drivers/gpu/drm/panel/panel-himax-hx83112a.c       | 275 +++++++++++++++++++--
 2 files changed, 266 insertions(+), 20 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261219-duolite-top-panel-a56cca505d81

Best regards,
-- 
Aaron Kling <webgeek1234@gmail.com>

