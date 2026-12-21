From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH 0/2] clk: qcom: gcc-msm8917: fix Venus vcodec0 clock
 configuration
Date: Mon, 21 Dec 2026 18:39:37 +0100
Message-Id: <20261221-b4-gcc-msm8917-venus-clks-v1-0-3ce1fb96cab8@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBBEf6Xs2UUToq3+inhI4iZdtalk2yKU/
 ruJXgbeMPNWEMpMApdmhUwLC4+pgNo14HubIiHfC4M+6JPSWqEzGL3HQYburFpcKM2C/vUsYak
 NnQnKHAnK/50p8Ofnvt7+LLN7kJ+qsC6cFUKXbfJ9rcbMkdN+sDJRhm37AhM5PgidAAAA
X-Change-ID: 20261221-b4-gcc-msm8917-venus-clks-cae7f84f145e
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797874787; l=1467;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=C3LsEyeN3cXbvoTYmcnDmviaBQa6Iw9uIbV/7Ocn26w=;
 b=p/Dm1ub0ma3/bgxGHOc0iFiJseXDCiy1wg4+PSjkbFbOXzqeAmBaUYiIHfASYU6gjaXw4o0Vk
 HI06kgG6a6bDVbqkdgMDyhGzT0IldX4TNrsMpfb6R0O/MVW8OkJnSAe
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series submits two fixes authored by Barnabás Czémán for
the Venus video codec clocks in gcc-msm8917:

1. Use a dedicated MSM8937 parent map and parent data array for
   vcodec0_clk_src so P_GPLL6 maps to selector 2 instead of selector 3
   from gcc_cpp_map on MSM8937 and SDM439.
2. Mark gcc_venus0_core0_vcodec0_clk with BRANCH_HALT_SKIP so enabling
   it votes cleanly while the HW-controlled VENUS_CORE0 GDSC is
   collapsed.

Both fixes are runtime prerequisites for a separate MSM8937 Venus
enablement series (DT binding, venus driver resources, and msm8937.dtsi
node). Because the repository history available locally is shallow, no
Fixes tags are included.

Tested on Motorola Moto G5S (motorola-montana, MSM8937) running Linux
7.4.0 with the separate MSM8937 Venus series applied: /dev/video0 and
/dev/video1 registered cleanly and mpv --hwdec=v4l2m2m-copy decoded
720p30 H.264 to EOF with zero Venus, HFI, or IOMMU errors.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Barnabás Czémán (2):
      clk: qcom: gcc-msm8917: fix vcodec clock parent map
      clk: qcom: gcc-msm8917: fix stuck venus0_core0 clock

 drivers/clk/qcom/gcc-msm8917.c | 22 +++++++++++++++++-----
 1 file changed, 17 insertions(+), 5 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261221-b4-gcc-msm8917-venus-clks-cae7f84f145e

Best regards,
--  
Devon Openheim <devopenm@proton.me>

