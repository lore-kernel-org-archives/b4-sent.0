From: Yong Zhang <zy349931@163.com>
Subject: [PATCH v6 0/2] drm/msm/dsi: reparent the DISPCC link clocks at
 runtime
Date: Mon, 14 Dec 2026 08:03:31 +0800
Message-Id: <20261214-rcg-v6-v6-0-7e9915cdddea@163.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqAIBAF0KsMf52QYiN5lWgRNdpsKhQiCO8e9
 A7wXlQpKhWRXhS5tep5IBJ3hHVfjixGN0SC6x1bZ70pazY3mzEMdrTsU1gYHeEqkvT5o2lu7QO
 4eXrVWAAAAA==
X-Change-ID: 20261214-rcg-v6-97519164f7a6
To: konradybcio@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797206614; l=2276;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=ENxCvFObwvrMOHXJQiTF+cs/PDLXANBZ+UBnyhTKOG8=;
 b=wVnYiVAQCV8aVEpsqONV0XhEw6ONMiqhH16i+3xJc1CyoBdLm8D/oomYHii+AGk4cWVzzK3fa
 K+MrCNJlYWUAZzwjzSFHKoTad5hdN6IF5NiDZBXY5IiSQn/8/uzmIbJ
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series makes the DISPCC byte and pixel RCGs reparent to the DSI PHY
PLLs at runtime instead of through assigned-clock-parents, which are
applied at probe time while the PLLs are not running.

Patch 1 moves the reparenting into the DSI driver, after the PHY has been
enabled.  The link clocks are not enabled yet at that point, so the
driver prepares the PLLs around the mux update and the rate changes and
drops the reference afterwards; the link clock enable takes its own
reference.  Patch 2 drops assigned-clock-parents from the DTS and passes
the PLL and RCG clocks to the DSI hosts; a bonded slave takes the master
PHY PLL clocks.

The clocks are fetched optionally, so platforms that still assign the
parents in DT are not affected.  The new DT requires a kernel with the
runtime reparenting; the DTB and the kernel are shipped together.

The dsi-controller binding update that allows the additional clocks was
posted separately.

Tested on the Xiaomi Pad 6S Pro (sm8550): the display and its clock tree
work, and no RCG update or PLL lock failure is logged.

Changes in v6:
  - The DISPCC RCG flag changes from v4 are dropped: the DSI driver now
    prepares the PLLs itself, so CLK_OPS_PARENT_ENABLE is not needed.
  - The v5 cover was posted, but the follow-up patches could not be
    delivered by the mail provider; this series is sent via the web
    endpoint.

Signed-off-by: Yong Zhang <zy349931@163.com>
---
Yong Zhang (2):
      drm/msm/dsi: reparent the DISPCC link clocks at runtime
      arm64: dts: qcom: reparent the DSI link clocks at runtime

 arch/arm64/boot/dts/qcom/sar2130p.dtsi             |  32 +++--
 arch/arm64/boot/dts/qcom/sm8550.dtsi               |  32 +++--
 .../boot/dts/qcom/sm8650-ayaneo-pocket-s2.dts      |  15 ++-
 arch/arm64/boot/dts/qcom/sm8650.dtsi               |  32 +++--
 drivers/gpu/drm/msm/dsi/dsi.h                      |   1 -
 drivers/gpu/drm/msm/dsi/dsi_cfg.c                  |   2 +-
 drivers/gpu/drm/msm/dsi/dsi_host.c                 | 134 ++++++++++++++-------
 7 files changed, 163 insertions(+), 85 deletions(-)
---
base-commit: 09a36f3815fa2b8b490d085bd52abe1817fe9b25
change-id: 20261214-rcg-v6-97519164f7a6

Best regards,
-- 
Yong Zhang <zy349931@163.com>

