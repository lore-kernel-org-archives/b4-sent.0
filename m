From: Ben Grisdale <bengris32@protonmail.ch>
Subject: [PATCH v2 0/5] thermal/drivers/mediatek: Sampling mode, mobile
 calibration & MT6797 support
Date: Mon, 21 Dec 2026 12:13:33 +0000
Message-Id: <20261221-mt6797-thermal-support-v2-0-3ba853f2f264@protonmail.ch>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ6CMBBFr0K6tqatQsGV9zAsCgx2DLTNtBAN4
 e4CHsDlS95/f2ERCCGyW7YwghkjereBOmWstcY9gWO3MVNCFVKJCx9ToSvNkwUazcDjFIKnxJu
 860CXwui+ZNs4EPT4PsKP+sdxal7Qpr22GxZj8vQ5nme5e39PZskFl1Ve5T1IWcrrPZBP3o0Gh
 3NrWb2u6xejW59G0gAAAA==
X-Change-ID: 20261203-mt6797-thermal-support-b5dde780a7f8
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Sascha Hauer <s.hauer@pengutronix.de>, 
 Henry Yen <henry.yen@mediatek.com>
Cc: Roman Vivchar <rva333@protonmail.com>, linux-pm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797855223; l=3689;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=+U42rWRN1cBv2saHQ7tTbFd2aRD6fmAml97z+2+ZSFA=;
 b=TiTLftqE1Lsl+SbUOMa2W8D+rBGkg9c3gkuCiaKhsh9OCKwWS5UmtJtwRnjllYgAgN3yyI0mh
 ysZWm8ICwKyDLd1Zy/YYShJx2JErQPqkBtkB4q5E1DRCUpC6PbplDhW
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This patch series adds support to the MediaTek auxadc thermal driver
for adjusting the sampling mode of sensors, mobile (MT67xx) efuse
calibration support and support for the auxadc thermal sensors
of the MT6797 SoC.

Currently, the auxadc thermal driver classifies "versions" of
thermal sensors as V1 - V3. For MT67xx, a new "V1.5" version is
added with the mobile specific efuse calibration handling. Aside
from the differences in efuse layout, the hardware seems closer
to V1 than V2 / V3.

Though, I myself am not at all sure if "V1.5" is a real version
that is formally defined by MediaTek. I only named it V1.5
since it is mostly V1 with a close to V2 efuse layout.

In the future it may be worth getting rid of the whole "versions"
classification altogether. Instead, move each existing version's
behaviour into an explicit field in platform data, i.e.

        if (mt->conf->version != MTK_THERMAL_V1 &&
            mt->conf->version != MTK_THERMAL_V1_5)
                mtk_thermal_release_periodic_ts(mt, auxadc_base);

Would become

        if (mt->conf->release_periodic_ts)
                mtk_thermal_release_periodic_ts(mt, auxadc_base);

And the same would be done for efuse value extraction / raw_to_mcelsius,
that way, there would be no debate over which versions actually exist
and the driver would be able to support an arbitrary combination of
thermal characteristics for any platforms which are outliers from the
rest.

The associated device tree updates (adding the thermal controller
node) will be submitted in a later series that includes many fixups
for the existing MT6797 device tree.

This series has been tested on a 96boards Helio X20 development board.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
Changes in v2:
- New patch: return THERMAL_TEMP_INVALID for raw == 0 in
  raw_to_mcelsius_v2() (identified by Shasiko) and then do
  the same for raw_to_mcelsius_v1_5().
- Avoid left-shift of negative value when negating the result in
  raw_to_mcelsius_v1_5()
- Share the first half of the V1 efuse parsing code with V1.5
  instead of duplicating it.
- Link to v1: https://patch.msgid.link/20261203-mt6797-thermal-support-v1-0-19595fe11814@protonmail.ch

To: "Rafael J. Wysocki" <rafael@kernel.org>
To: Daniel Lezcano <daniel.lezcano@kernel.org>
To: Zhang Rui <rui.zhang@intel.com>
To: Lukasz Luba <lukasz.luba@arm.com>
To: Matthias Brugger <matthias.bgg@gmail.com>
To: AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Sascha Hauer <s.hauer@pengutronix.de>
To: Henry Yen <henry.yen@mediatek.com>
Cc: linux-pm@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-mediatek@lists.infradead.org
Cc: devicetree@vger.kernel.org

---
Ben Grisdale (3):
      thermal/drivers/mediatek: Return invalid temperature for raw == 0
      thermal/drivers/mediatek: Add efuse calibration support for mobile SoCs
      thermal/drivers/mediatek: Add support for setting sampling mode per SoC

Roman Vivchar (2):
      dt-bindings: thermal: mediatek,thermal: Add MT6797
      thermal/drivers/mediatek: Add MT6797 support

 .../bindings/thermal/mediatek,thermal.yaml         |   1 +
 drivers/thermal/mediatek/auxadc_thermal.c          | 192 ++++++++++++++++++++-
 2 files changed, 187 insertions(+), 6 deletions(-)
---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261203-mt6797-thermal-support-b5dde780a7f8

Best regards,
--  
Ben Grisdale <bengris32@protonmail.ch>

