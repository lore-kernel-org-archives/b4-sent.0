From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 00:35:06 +0000
Subject: [PATCH v3 1/4] clk: samsung: Undo PLL enable on lock timeout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-clk-exynos7-fsys0-hsic-v3-1-6e9545fa24b4@gmail.com>
References: <20261221-clk-exynos7-fsys0-hsic-v3-0-6e9545fa24b4@gmail.com>
In-Reply-To: <20261221-clk-exynos7-fsys0-hsic-v3-0-6e9545fa24b4@gmail.com>
To: krzk@kernel.org, bmasney+clk@redhat.com, jbrunet+clk@baylibre.com, 
 cw00.choi@samsung.com, robh@kernel.org, s.nawrocki@samsung.com, 
 sboyd@kernel.org, conor+dt@kernel.org, peter.griffin@linaro.org
Cc: linux-samsung-soc@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-clk@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813305; l=1584;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=Jiwj11TWIyKah5tDLU11sdzGIGYojrlsLW8DscBYtE0=;
 b=cHpzOlmgz+IMpj0qKYadwF7Yu5dTC1KkqLOu238VKZcUORhxug6kP6JDJafxMTQpzSE/EorEe
 w3WR8HrRUZGAegfejbovnnbQfZqRZFB0o5CqtGp+G0GP1EmFD1DMe3T
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the PLL fails to lock, the clock core releases its parent without
calling the failing clock's disable callback. This can leave the PLL
enabled with an enable count of zero.

On timeout clear the enable bit only if this call set it. Read the
current value to preserve unrelated fields and leave a PLL enabled
by firmware alone.

Fixes: 44a9e78f9242 ("clk: samsung: Prevent potential endless loop in the PLL ops")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/clk/samsung/clk-pll.c | 17 ++++++++++++-----
 1 file changed, 12 insertions(+), 5 deletions(-)

diff --git a/drivers/clk/samsung/clk-pll.c b/drivers/clk/samsung/clk-pll.c
index 3d837bd..286eec1 100644
--- a/drivers/clk/samsung/clk-pll.c
+++ b/drivers/clk/samsung/clk-pll.c
@@ -100,13 +100,20 @@ static int samsung_pll_lock_wait(struct samsung_clk_pll *pll,
 static int samsung_pll3xxx_enable(struct clk_hw *hw)
 {
 	struct samsung_clk_pll *pll = to_clk_pll(hw);
-	u32 tmp;
+	u32 enable = BIT(pll->enable_offs);
+	u32 val;
+	int ret;
 
-	tmp = readl_relaxed(pll->con_reg);
-	tmp |= BIT(pll->enable_offs);
-	writel_relaxed(tmp, pll->con_reg);
+	val = readl_relaxed(pll->con_reg);
+	writel_relaxed(val | enable, pll->con_reg);
 
-	return samsung_pll_lock_wait(pll, BIT(pll->lock_offs));
+	ret = samsung_pll_lock_wait(pll, BIT(pll->lock_offs));
+	if (ret && !(val & enable)) {
+		val = readl_relaxed(pll->con_reg);
+		writel_relaxed(val & ~enable, pll->con_reg);
+	}
+
+	return ret;
 }
 
 static void samsung_pll3xxx_disable(struct clk_hw *hw)

-- 
2.56.1

