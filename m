From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/3] clk: samsung: exynos7: Keep PERIC clocks on and expose
 MCT and AUD
Date: Sun, 20 Dec 2026 09:05:16 +0000
Message-Id: <20261220-clk-exynos7-peric-mct-aud-v1-0-a3b2fd8d6c1c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2Nyw6CMBBFf4XM2kmgFor8imHRTgetysO2GAzh3
 63i8iT33LNCYO84QJOt4PnlghuHBMUhA7rq4cLobGIQuagKIXKkxx15eQ9jUDgll7CniHq2aE2
 lDdHJlIYh+ZPnzi2/73O7c5jNjSl+D/8Lz885ReM+A6MDI41972KT5SQMKVaqq7VM9dJWVh+Vz
 mWdqGNlrTQsJLTb9gGVfylUyQAAAA==
X-Change-ID: 20261220-clk-exynos7-peric-mct-aud-db6abcc9b5be
To: krzk@kernel.org, bmasney+clk@redhat.com, sboyd@kernel.org, 
 jbrunet+clk@baylibre.com, s.nawrocki@samsung.com, cw00.choi@samsung.com, 
 robh@kernel.org, peter.griffin@linaro.org, conor+dt@kernel.org
Cc: devicetree@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-arm-kernel@lists.infradead.org, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757516; l=1234;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=AvDissUGOPedCLws+bI3WnBnZfYpXrR4I887iUeIdDs=;
 b=YB7GJFc7mK3peOt4jfuw3AsJ6gJbD88tEiMqiSaypGGIgjNvcoSQ6x2kIe344mi9D4kqkh8U5
 rjE7/8O2VZDAnXInYlOjL7ucckSRRoTvrMf2pFIF10dltfGJdLfN6vn
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The first patch fixes a last-user clock disable that can prevent
access to the PERIC register banks. It can be applied independently.
The remaining patches expose the MCT gate, AUD UART and the SRAM
controller gate needed alongside ACLK_ADMA for LPASS reset.

OpenAI Codex (GPT-6) assisted with a review of kernel conflicts,
matching, error paths and submission rules, then revised the code,
bindings and commit messages. Checks included git apply, checkpatch,
arm64 W=1 object builds and targeted DT schema validation. These
revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (3):
      clk: samsung: exynos7: Keep the PERIC bus clocks enabled
      dt-bindings: clock: exynos7: Add MCT, AUD UART and SRAM clock IDs
      clk: samsung: exynos7: Expose MCT, AUD UART and SRAM clocks

 drivers/clk/samsung/clk-exynos7.c       | 21 +++++++++++++++++----
 include/dt-bindings/clock/exynos7-clk.h |  8 ++++++--
 2 files changed, 23 insertions(+), 6 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-clk-exynos7-peric-mct-aud-db6abcc9b5be

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

