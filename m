From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v3 0/4] clk: samsung: exynos7: Add FSYS0 HSIC and USB host
 clocks
Date: Mon, 21 Dec 2026 00:35:05 +0000
Message-Id: <20261221-clk-exynos7-fsys0-hsic-v3-0-6e9545fa24b4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5WPQW6DMBBFrxJ53anGg8FJVrlH1YWxB3AbIGUAB
 UXcvQ5Jq267/NKf99/clPAQWdRxd1MDz1Fi36WQveyUb1xXM8SQsiKkQhMh+PMn8HXperFQySI
 IjUQP3hN7jQ5tcVDp+DJwFa8b+O39kWUqP9iPd9qzMfDXlBbHR02VThh837ZxPO7QU+ktW1vtn
 UnTeSiCy6xDs0+pYhuCKZmMutObKGM/LNsXs95gv8KXZgFxrUxdDZOU9GNv6Kk+a0AwxHmuLVe
 I+lS3Lp5fk8kGn+m/QErA3BxsgVlmjQ5/geu6fgMVzxsSdQEAAA==
X-Change-ID: 20261220-clk-exynos7-fsys0-hsic-cc2ec10a0769
To: krzk@kernel.org, bmasney+clk@redhat.com, jbrunet+clk@baylibre.com, 
 cw00.choi@samsung.com, robh@kernel.org, s.nawrocki@samsung.com, 
 sboyd@kernel.org, conor+dt@kernel.org, peter.griffin@linaro.org
Cc: linux-samsung-soc@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-clk@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813305; l=1740;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=FRsSKx+xSxhHNEnN4pxD4XA0LsQE6iHWbZXcM0qALwo=;
 b=KjPW/MTmjhVYbXRrzieUC/1dDMj+0RMydHIvEzcLQyFXSfQv9DOZ8eeyFZvaesKTspFT91MkR
 zR0Q6fEaecQA+T8g6s08wmAYDO32uOrXypwwadw/ToYYomcNFnWb9/H
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Exynos7420 internal modem uses the FSYS0 HSIC PLL and host
clocks. Firmware can leave the PLL unprogrammed. Handle a zero
predivider and lock failure before registering the new clocks.

This is the clock part of the former HSIC series. It can be applied
without the USB2 PHY patches. A board using the modem needs both.

Changes in v3
- Split the clocks from the PHY as requested by Krzysztof Kozlowski.
- Add two fixes for PLL enable failures and zero predividers.
- Save HSIC PLL CON1 and restore it before CON0.
- Link to v2: https://lore.kernel.org/r/20261220-phy-samsung-usb2-exynos7420-hsic-v2-0-54976033741d@gmail.com

Changes in v2
- Preserve FSYS0_NR_CLK and size the provider from the last ID.
- Link to v1: https://lore.kernel.org/r/20261220-phy-samsung-usb2-exynos7420-hsic-v1-0-42e5517ef001@gmail.com

Sashiko flagged issues in v2. OpenAI Codex (GPT-6) assisted with
review, code, commit messages and local testing. The changes were
built on v7.4-rc7. They have not been tested on hardware.

---
Jiang Tianyou (4):
      clk: samsung: Undo PLL enable on lock timeout
      clk: samsung: Handle unprogrammed PLL35xx predividers
      dt-bindings: clock: exynos7: Add FSYS0 USB host and HSIC IDs
      clk: samsung: exynos7: Add the FSYS0 HSIC and USB host clocks

 drivers/clk/samsung/clk-exynos7.c       | 81 ++++++++++++++++++++++++++++++++-
 drivers/clk/samsung/clk-pll.c           | 34 +++++++++++---
 include/dt-bindings/clock/exynos7-clk.h | 12 +++++
 3 files changed, 119 insertions(+), 8 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-clk-exynos7-fsys0-hsic-cc2ec10a0769

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

