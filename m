From: Xingjian Du <xingjian.du97@gmail.com>
Date: Sun, 27 Dec 2026 23:38:39 -0500
Subject: [PATCH 1/6] clk: pxa: add determine_rate to muxes that have
 set_parent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-series-1-pxa27x-fixes-v1-1-a63c1416be8d@gmail.com>
References: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
In-Reply-To: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
To: Daniel Mack <daniel@zonque.org>, 
 Haojian Zhuang <haojian.zhuang@gmail.com>, 
 Robert Jarzmik <robert.jarzmik@free.fr>, 
 Russell King <linux@armlinux.org.uk>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Dominik Brodowski <linux@dominikbrodowski.net>
Cc: Arnd Bergmann <arnd@kernel.org>, soc@kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-clk@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xingjian Du <xingjian.du97@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798432719; l=1180;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=saM9ecqYJiJKaCjdNgWemetQY53prlxLEpvzWqBtX50=;
 b=lHCMNZCqYOdXMAxMXBEc7FdImsaK3nM139m2S3SDozws42SY1B9wGxT2BmzGeRK0hajKeltfI
 ZxsUmSDFlzBBjg3pqA/aW8Bd21PZzxBG4cFx6s5z71WW8OlaZ7DIZL1
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Clocks declared with MUX_RO_RATE_RO_OPS (such as the PXA27x system_bus,
memory, and lcd_base clocks) set .set_parent = dummy_clk_set_parent
without providing .determine_rate.

In __clk_core_init(), the common clock framework rejects any clock that
implements .set_parent without .determine_rate and returns -EINVAL. As a
result, these core clocks fail to register during boot.

Wire up clk_hw_determine_rate_no_reparent in MUX_RO_RATE_RO_OPS so the
clocks register cleanly while keeping their existing non-reparenting
behavior.

Signed-off-by: Xingjian Du <xingjian.du97@gmail.com>
---
 drivers/clk/pxa/clk-pxa.h | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/clk/pxa/clk-pxa.h b/drivers/clk/pxa/clk-pxa.h
index 7ec2d2821..695d02f22 100644
--- a/drivers/clk/pxa/clk-pxa.h
+++ b/drivers/clk/pxa/clk-pxa.h
@@ -22,6 +22,7 @@
 	static const struct clk_ops name ## _mux_ops = {	\
 		.get_parent = name ## _get_parent,		\
 		.set_parent = dummy_clk_set_parent,		\
+		.determine_rate = clk_hw_determine_rate_no_reparent, \
 	};							\
 	static const struct clk_ops name ## _rate_ops = {	\
 		.recalc_rate = name ## _get_rate,		\

-- 
2.98.0

