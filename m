From: Joseph Telaak <joseph@telaak.dev>
Date: Sun, 13 Dec 2026 17:21:19 -0500
Subject: [PATCH v8 2/7] clk: Forget the clk_core of an unregistered clk_hw
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-sf19a2890-sysm-v8-2-7a111a28557f@telaak.dev>
References: <20261213-sf19a2890-sysm-v8-0-7a111a28557f@telaak.dev>
In-Reply-To: <20261213-sf19a2890-sysm-v8-0-7a111a28557f@telaak.dev>
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: Thomas Bogendoerfer <tsbogend@alpha.franken.de>, 
 Chuanhong Guo <gch981213@gmail.com>, Yao Zi <me@ziyao.cc>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 linux-mips@vger.kernel.org, linux-clk@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Joseph Telaak <joseph@telaak.dev>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797200481; l=1461;
 i=joseph@telaak.dev; s=20261104; h=from:subject:message-id;
 bh=usrK2JM4tWcZ29lI21tSP10Xn+vvi/lFUhambEFfzkQ=;
 b=Ri/AB7C8h/O2JFDZAdZJUvnAVBttRvuaqdRkwCubo1BqSZDoHtv+z5Co9tRyhQzYxr6zzQKqR
 65WB73ibkvqCJeziey6WK+pDLy+t763mvzaXJ2GfpsBWMRJlgHEWiMd
X-Developer-Key: i=joseph@telaak.dev; a=ed25519;
 pk=oQI+UfddlZ0wK2ac4WKOGNjUl1ZEN8j9ZVFSqEDoNP0=
X-Endpoint-Received: by B4 Relay for joseph@telaak.dev/20261104 with auth_id=1404
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

clk_unregister() frees the clk_core once its last reference goes, but
leaves the clk_hw pointing at it. A lookup that got the clk_hw from a
provider before the clock went away then reaches clk_hw_create_clk(),
which takes a reference on the freed clk_core.

Now that clk_hw_create_clk() reads hw->core under clk_prepare_lock(),
clear it under the same lock when the clock is unregistered. Such a
lookup then gets -EPROBE_DEFER, as for a clk_hw not registered yet.

The window has always been there for a consumer racing the removal of
a provider. A provider that hands out its clk_hws before registering
them and unregisters them when its probe fails opens it wider.

Signed-off-by: Joseph Telaak <joseph@telaak.dev>
---
 drivers/clk/clk.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/clk/clk.c b/drivers/clk/clk.c
index 76fdfb82175e..b65dcfd2e653 100644
--- a/drivers/clk/clk.c
+++ b/drivers/clk/clk.c
@@ -4710,6 +4710,13 @@ void clk_unregister(struct clk *clk)
 	hash_del(&clk->core->hashtable_node);
 	hlist_del_init(&clk->core->child_node);
 
+	/*
+	 * A lookup may still hold the clk_hw. Let clk_hw_create_clk() see that
+	 * it has no clk_core any more, instead of taking a reference on one
+	 * that is about to be freed.
+	 */
+	clk->core->hw->core = NULL;
+
 	if (clk->core->prepare_count)
 		pr_warn("%s: unregistering prepared clock: %s\n",
 					__func__, clk->core->name);

-- 
Git-155)

