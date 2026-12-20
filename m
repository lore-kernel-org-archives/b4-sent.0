From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v2 0/3] clk: samsung: exynos7: Keep peripheral buses
 accessible and expose MCT and AUD
Date: Sun, 20 Dec 2026 14:54:01 +0000
Message-Id: <20261220-clk-exynos7-peric-mct-aud-v2-0-391eae0b2f32@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42PQY7CMAxFr1JljVEaSlNYcY8RC9txIUBbJkkrE
 OrdCWUOMMsnfb///VJRgpeo9sVLBZl89EOfwawKxWfsTwLeZVZGm7o0RgPfriCPZz9EC/d8y9B
 xAhwdOKqRmHe0JVH5/h6k9Y/F/XP8chzpIpw+wr9EkN8xl6ZvTBFGAR66zqd9odkQW7G2bbDK7
 VtXO9xY1FWTqRXrXEViKvWxn31MQ3guj0zlIvvH5qkEDbgh07rG1Vzy4dShv63zBHWc5/kN/47
 tIyABAAA=
X-Change-ID: 20261220-clk-exynos7-peric-mct-aud-db6abcc9b5be
To: cw00.choi@samsung.com, krzk@kernel.org, sboyd@kernel.org, 
 s.nawrocki@samsung.com, conor+dt@kernel.org, bmasney+clk@redhat.com, 
 jbrunet+clk@baylibre.com, robh@kernel.org, peter.griffin@linaro.org
Cc: devicetree@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-samsung-soc@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, linux-clk@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797778441; l=1431;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=SWx1xJWzVUmds2IsAXaB2hb/wWT9HYUELmtsLwmAedw=;
 b=9AI6S3+iw+QjjcbMzYLFyaMWjZEHxjxAjpkW3nPW70nUR0Qbt7ExVyMaPHIjrOkJnFn8ZBMUP
 JZv2yimmVXnCtpkxk6LxjZz/sBaVT8YZODw8zf/FwYOFkB63LC/wSn9
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The first patch fixes the PERIC bus clocks independently. The next
two patches add the MCT and audio clocks. ACLK_SRAMC and ACLK_ADMA
supply the SRAM and DMA clocks used by Exynos7420 LPASS [1].

[1] https://lore.kernel.org/r/20261220-mfd-exynos-lpass-exynos7420-v1-0-76a3c0d303cf@gmail.com

Changes in v2
- Register PCLK_MCT only after the binding defines its ID.
- Keep the PERIS bus clock enabled and save its gate on suspend.
- Size PERIS and AUD clock tables locally, preserving existing macros.
- Link to v1: https://lore.kernel.org/r/20261220-clk-exynos7-peric-mct-aud-v1-0-a3b2fd8d6c1c@gmail.com

OpenAI Codex (GPT-6) assisted with review, code, commit messages and
local validation. These revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (3):
      clk: samsung: exynos7: Keep the PERIC bus clocks enabled
      dt-bindings: clock: exynos7: Add MCT, AUD UART and SRAM clock IDs
      clk: samsung: exynos7: Keep PERIS accessible and expose MCT and AUD clocks

 drivers/clk/samsung/clk-exynos7.c       | 29 ++++++++++++++++++++++-------
 include/dt-bindings/clock/exynos7-clk.h |  6 ++++++
 2 files changed, 28 insertions(+), 7 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-clk-exynos7-peric-mct-aud-db6abcc9b5be

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

