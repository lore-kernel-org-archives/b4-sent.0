From: Petr Hodina <petr.hodina@protonmail.com>
Subject: [PATCH 0/2] drm/msm/dpu: qcom: keep display running from breaking
 DSI bring-up on SDM845
Date: Thu, 24 Dec 2026 11:00:35 +0100
Message-Id: <20261224-beryllium-dpu-v1-0-0b1ce731df8f@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBBA0V+RWWuiI56/IhbKYMQrrQoR/65Yn
 sW9FxjSTAZy7wJNOxteZgfpe1D31dyR4MYZMMBYIoZCkT7Hke0kmtUKFVZRkkUo4xTBNaumlo/
 vV5S/jVUD1ds7gft+AN6SO1xxAAAA
X-Change-ID: 20261223-beryllium-dpu-b3a579521682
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798106441; l=1528;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=Fu5kp2DZw3uOdNaUrdvialn6tiP7wuOqBuDxMpj66GQ=;
 b=xsw9D6AMLtXXUO3EmufSLV1OCajLQVhZCPUIAPaKoP6H+CXMeDqP82sB4QdYcfkynihBCjCU5
 5jw8l2oyLM0BWGFGRQIMjP0+YUpLLOHodl7geITxykjIVt6bwsJZGmK
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Xiaomi Poco F1 (SDM845, sdm845-xiaomi-beryllium) the bootloader
hands over with the display pipeline running: INTF_1 keeps sending
frames to the DSI host and the MDP clock is running from the bootloader's
configuration.

The kernel then sets up the DSI host and PHY under a live stream. Panel DCS
reads fail and the link collects FIFO errors.

Two issues to fix to get the panel working:

 1. dispcc-sdm845 registers the MDP root clock with clk_rcg2_shared_ops
    which parks it on XO at init. That slows down a pipeline that is
    still scanning out. Use clk_rcg2_shared_no_init_park_ops which
    leaves the frequency alone at registration.

 2. DPU does not stop timing engines it did not start. Stop every
    running INTF timing engine at DPU init before any modeset touches
    the interfaces and wait for the engine to finish its current frame.

Tested on beryllium, enchilda, blueline, judyp.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
Petr Hodina (2):
      clk: qcom: dispcc-sdm845: do not park the MDP clock the bootloader left running
      drm/msm/dpu: stop the timing engines the bootloader left running

 drivers/clk/qcom/dispcc-sdm845.c        |  2 +-
 drivers/gpu/drm/msm/disp/dpu1/dpu_kms.c | 36 +++++++++++++++++++++++++++++++++
 2 files changed, 37 insertions(+), 1 deletion(-)
---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261223-beryllium-dpu-b3a579521682

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

