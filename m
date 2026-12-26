From: Bin Kong <0x200kb@gmail.com>
Subject: [PATCH 0/2] clk: qcom: clk-rcg: Fix DSI bypass2 and esc divider
 calculation
Date: Sun, 27 Dec 2026 02:03:33 +0800
Message-Id: <20261227-lumia-03-clk-rcg-dsi-v1-0-92ddf380ee8b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHUBMGsC/yXMTQ6CMBBA4auQWTtJW4NEr2Jc9GcKgwikQw0J4
 e5UXH6L9zYQSkwCj2qDRF8WnsYCfanAd3ZsCTkUg1Hmpo1qcMgftqiu6Ic3Jt9iEMYYyKnG6Xs
 dLZR0ThR5PbfP19+SXU9++b1g3w+VKmjleAAAAA==
X-Change-ID: 20261207-lumia-03-clk-rcg-dsi-fdeb07b195fa
To: Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Bjorn Andersson <andersson@kernel.org>, Stephen Boyd <sboyd@kernel.org>
Cc: linux-kernel@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-clk@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 stable@vger.kernel.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308215; l=1268;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=LJKEf7QaGB/MF62PS9RyA7ZR5/3VTkHQDtnprVEnUbw=;
 b=UpPN5rkadXMUI5jXn/kO+Y/HkI9duU2Umh0mcJVxt4Vitr/m6eeL7UeM79z++kqEJYrpAsxw3
 maP8ohD+XY2DxkGlvC+MM7g+G969Qk22NZcZzb3QUMU6FciaPIcLSEW
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This small series fixes two divider bugs in the MSM8960/APQ8064 DSI RCG
clock ops in drivers/clk/qcom/clk-rcg.c, encountered while bringing up a
MIPI DSI0 command-mode panel on Nokia Lumia 1020 (MSM8960):

1. clk_rcg_bypass2_set_rate() preserves whatever pre-divider boot firmware
   left in NS instead of setting pre_div = 1 to match
   clk_rcg_bypass2_determine_rate().
2. clk_rcg_esc_determine_rate() and clk_rcg_esc_set_rate() use truncating
   integer division, which can drive the MIPI DSI escape clock above the
   requested rate (and above the 20 MHz LP specification).

Tool disclosure: an AI coding assistant assisted with investigating these
bugs and drafting the patches. Both fixes were verified on real MSM8960
hardware (Nokia Lumia 1020 RM-875) running Linux 6.12 and rebased cleanly
onto linux-next (next-20261221).

---
Bin Kong (2):
      clk: qcom: clk-rcg: Bypass pre-divider in clk_rcg_bypass2_set_rate()
      clk: qcom: clk-rcg: Round up divider in clk_rcg_esc ops

 drivers/clk/qcom/clk-rcg.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261207-lumia-03-clk-rcg-dsi-fdeb07b195fa

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

