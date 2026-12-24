From: Petr Hodina <petr.hodina@protonmail.com>
Date: Thu, 24 Dec 2026 11:00:36 +0100
Subject: [PATCH 1/2] clk: qcom: dispcc-sdm845: do not park the MDP clock
 the bootloader left running
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-beryllium-dpu-v1-1-0b1ce731df8f@protonmail.com>
References: <20261224-beryllium-dpu-v1-0-0b1ce731df8f@protonmail.com>
In-Reply-To: <20261224-beryllium-dpu-v1-0-0b1ce731df8f@protonmail.com>
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, freedreno@lists.freedesktop.org, 
 David Heidelberg <david@ixit.cz>, Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798106441; l=985;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=HoKskvstok+01cCz1KpxCH4duDipdv2QEHQr92n6R9k=;
 b=k3ZoQ3oC5dNwlIX+kF8o/7SPFtY1CftcbEEON83wKxoD6k3qeJ91faXhai4oS54KuVgNYHV08
 QwksMydDyfuBzUtK4MTX8KkDEP56uGZoV1QHcGxPyJ7d/rwNkjbXAif
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the bootloader leaves the display running, the clock driver parks
the MDP root clock on the 19.2 MHz crystal clock at registration, which
slows down a pipeline that is still scanning out.

Switch that clock to clk_rcg2_shared_no_init_park_ops, which leaves the
frequency unchanged at registration.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 drivers/clk/qcom/dispcc-sdm845.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/qcom/dispcc-sdm845.c b/drivers/clk/qcom/dispcc-sdm845.c
index 6ad6c4f5d337..e060097be413 100644
--- a/drivers/clk/qcom/dispcc-sdm845.c
+++ b/drivers/clk/qcom/dispcc-sdm845.c
@@ -265,7 +265,7 @@ static struct clk_rcg2 disp_cc_mdss_mdp_clk_src = {
 		.name = "disp_cc_mdss_mdp_clk_src",
 		.parent_data = disp_cc_parent_data_3,
 		.num_parents = ARRAY_SIZE(disp_cc_parent_data_3),
-		.ops = &clk_rcg2_shared_ops,
+		.ops = &clk_rcg2_shared_no_init_park_ops,
 	},
 };
 

-- 
2.56.1

