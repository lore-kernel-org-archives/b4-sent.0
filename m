From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Tue, 08 Dec 2026 22:35:15 +0100
Subject: [PATCH v2 2/2] clk: tests: Add orphan reparenting tests for
 CLK_OPS_PARENT_ENABLE
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-clk-orphan-reparent-unprepared-v2-2-d961c19c6cca@gmail.com>
References: <20261208-clk-orphan-reparent-unprepared-v2-0-d961c19c6cca@gmail.com>
In-Reply-To: <20261208-clk-orphan-reparent-unprepared-v2-0-d961c19c6cca@gmail.com>
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: Brian Masney <masneyb@kernel.org>, linux-clk@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796765714; l=9436;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=5zfxImGESTGPjTU5m28vVJ8ET6gQUxXseOg2dLboNL4=;
 b=sv9rKUf+T5W0Ni7WvaQpCUr/k/aHci/zIF6HEo+94VYmo0937R4EBRmisv7y2DYErB3fayw+h
 hQ7tL+I5KP7D6Qmu7r64uimOa1DLuITvxjxkvlEf3teKb5opYysa610
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a KUnit suite covering CLK_OPS_PARENT_ENABLE orphan clocks whose
parent registers after the child:

- Unprepared: updates parent and rate without preparing or enabling the
  parent.
- Prepared only: migrates prepare count, leaves the parent disabled, and
  balances on clk_unprepare().
- Prepared and enabled: migrates prepare and enable counts and balances
  on clk_disable_unprepare().

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/clk/clk_test.c | 239 +++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 239 insertions(+)

diff --git a/drivers/clk/clk_test.c b/drivers/clk/clk_test.c
index 0505ed357..a8faed01f 100644
--- a/drivers/clk/clk_test.c
+++ b/drivers/clk/clk_test.c
@@ -1443,6 +1443,244 @@ clk_orphan_two_level_root_last_test_suite = {
 	.test_cases = clk_orphan_two_level_root_last_test_cases,
 };
 
+struct clk_orphan_parent_enable_parent_ctx {
+	struct clk_hw hw;
+	unsigned int prepare_count;
+	unsigned int unprepare_count;
+	unsigned int enable_count;
+	unsigned int disable_count;
+};
+
+struct clk_orphan_parent_enable_ctx {
+	struct clk_orphan_parent_enable_parent_ctx parent_ctx;
+	struct clk_hw orphan_hw;
+	bool orphan_registered;
+	bool parent_registered;
+};
+
+/* Unregister the child before the parent. */
+static void clk_orphan_parent_enable_unregister(void *data)
+{
+	struct clk_orphan_parent_enable_ctx *ctx = data;
+
+	if (ctx->orphan_registered)
+		clk_hw_unregister(&ctx->orphan_hw);
+	if (ctx->parent_registered)
+		clk_hw_unregister(&ctx->parent_ctx.hw);
+}
+
+static int clk_orphan_parent_enable_prepare(struct clk_hw *hw)
+{
+	struct clk_orphan_parent_enable_parent_ctx *ctx =
+		container_of(hw, struct clk_orphan_parent_enable_parent_ctx, hw);
+
+	ctx->prepare_count++;
+	return 0;
+}
+
+static void clk_orphan_parent_enable_unprepare(struct clk_hw *hw)
+{
+	struct clk_orphan_parent_enable_parent_ctx *ctx =
+		container_of(hw, struct clk_orphan_parent_enable_parent_ctx, hw);
+
+	ctx->unprepare_count++;
+}
+
+static int clk_orphan_parent_enable_enable(struct clk_hw *hw)
+{
+	struct clk_orphan_parent_enable_parent_ctx *ctx =
+		container_of(hw, struct clk_orphan_parent_enable_parent_ctx, hw);
+
+	ctx->enable_count++;
+	return 0;
+}
+
+static void clk_orphan_parent_enable_disable(struct clk_hw *hw)
+{
+	struct clk_orphan_parent_enable_parent_ctx *ctx =
+		container_of(hw, struct clk_orphan_parent_enable_parent_ctx, hw);
+
+	ctx->disable_count++;
+}
+
+static unsigned long clk_orphan_parent_enable_recalc_rate(struct clk_hw *hw,
+							  unsigned long parent_rate)
+{
+	return DUMMY_CLOCK_INIT_RATE;
+}
+
+static const struct clk_ops clk_orphan_parent_enable_parent_ops = {
+	.prepare = clk_orphan_parent_enable_prepare,
+	.unprepare = clk_orphan_parent_enable_unprepare,
+	.enable = clk_orphan_parent_enable_enable,
+	.disable = clk_orphan_parent_enable_disable,
+	.recalc_rate = clk_orphan_parent_enable_recalc_rate,
+};
+
+static struct clk_orphan_parent_enable_ctx *
+clk_orphan_parent_enable_register_orphan(struct kunit *test)
+{
+	struct clk_orphan_parent_enable_ctx *ctx;
+	int ret;
+
+	ctx = kunit_kzalloc(test, sizeof(*ctx), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, ctx);
+	KUNIT_ASSERT_EQ(test,
+			kunit_add_action_or_reset(test,
+						  clk_orphan_parent_enable_unregister,
+						  ctx),
+			0);
+
+	ctx->orphan_hw.init = CLK_HW_INIT("test-orphan-parent-enable-child",
+					  "test-orphan-parent-enable-parent",
+					  &clk_dummy_single_parent_ops,
+					  CLK_OPS_PARENT_ENABLE);
+	ret = clk_hw_register(NULL, &ctx->orphan_hw);
+	KUNIT_ASSERT_EQ(test, ret, 0);
+	ctx->orphan_registered = true;
+	KUNIT_ASSERT_NULL(test, clk_hw_get_parent(&ctx->orphan_hw));
+
+	return ctx;
+}
+
+static int
+clk_orphan_parent_enable_register_parent(struct clk_orphan_parent_enable_ctx *ctx)
+{
+	int ret;
+
+	ctx->parent_ctx.hw.init =
+		CLK_HW_INIT_NO_PARENT("test-orphan-parent-enable-parent",
+				      &clk_orphan_parent_enable_parent_ops,
+				      0);
+
+	ret = clk_hw_register(NULL, &ctx->parent_ctx.hw);
+	if (!ret)
+		ctx->parent_registered = true;
+
+	return ret;
+}
+
+/*
+ * Reparenting an unprepared CLK_OPS_PARENT_ENABLE orphan updates its
+ * parent and rate without preparing or enabling the parent.
+ */
+static void clk_test_orphan_parent_enable_unprepared(struct kunit *test)
+{
+	struct clk_orphan_parent_enable_ctx *ctx;
+	struct clk *orphan_clk;
+	int ret;
+
+	ctx = clk_orphan_parent_enable_register_orphan(test);
+	orphan_clk = clk_hw_get_clk_kunit(test, &ctx->orphan_hw, __func__);
+	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, orphan_clk);
+	KUNIT_ASSERT_EQ(test, clk_get_rate(orphan_clk), 0);
+
+	ret = clk_orphan_parent_enable_register_parent(ctx);
+	KUNIT_ASSERT_EQ(test, ret, 0);
+
+	KUNIT_EXPECT_PTR_EQ(test, clk_hw_get_parent(&ctx->orphan_hw),
+			    &ctx->parent_ctx.hw);
+	KUNIT_EXPECT_EQ(test, clk_get_rate(orphan_clk), DUMMY_CLOCK_INIT_RATE);
+	KUNIT_EXPECT_FALSE(test, clk_hw_is_prepared(&ctx->parent_ctx.hw));
+	KUNIT_EXPECT_FALSE(test, clk_hw_is_enabled(&ctx->parent_ctx.hw));
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.prepare_count, 0);
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.unprepare_count, 0);
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.enable_count, 0);
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.disable_count, 0);
+}
+
+/*
+ * Reparenting a prepared CLK_OPS_PARENT_ENABLE orphan migrates its
+ * prepare count while leaving the parent disabled.
+ */
+static void clk_test_orphan_parent_enable_prepared(struct kunit *test)
+{
+	struct clk_orphan_parent_enable_ctx *ctx;
+	struct clk *orphan_clk;
+	int ret;
+
+	ctx = clk_orphan_parent_enable_register_orphan(test);
+	orphan_clk = clk_hw_get_clk_kunit(test, &ctx->orphan_hw, __func__);
+	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, orphan_clk);
+	KUNIT_ASSERT_EQ(test, clk_prepare(orphan_clk), 0);
+
+	ret = clk_orphan_parent_enable_register_parent(ctx);
+	if (ret) {
+		clk_unprepare(orphan_clk);
+		KUNIT_ASSERT_EQ(test, ret, 0);
+	}
+
+	KUNIT_EXPECT_PTR_EQ(test, clk_hw_get_parent(&ctx->orphan_hw),
+			    &ctx->parent_ctx.hw);
+	KUNIT_EXPECT_EQ(test, clk_get_rate(orphan_clk), DUMMY_CLOCK_INIT_RATE);
+	KUNIT_EXPECT_TRUE(test, clk_hw_is_prepared(&ctx->parent_ctx.hw));
+	KUNIT_EXPECT_FALSE(test, clk_hw_is_enabled(&ctx->parent_ctx.hw));
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.prepare_count, 1);
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.unprepare_count, 0);
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.enable_count,
+			ctx->parent_ctx.disable_count);
+
+	clk_unprepare(orphan_clk);
+
+	KUNIT_EXPECT_FALSE(test, clk_hw_is_prepared(&ctx->parent_ctx.hw));
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.unprepare_count, 1);
+}
+
+/*
+ * Reparenting a prepared and enabled CLK_OPS_PARENT_ENABLE orphan
+ * migrates both prepare and enable counts to the parent.
+ */
+static void clk_test_orphan_parent_enable_prepared_enabled(struct kunit *test)
+{
+	struct clk_orphan_parent_enable_ctx *ctx;
+	struct clk *orphan_clk;
+	int ret;
+
+	ctx = clk_orphan_parent_enable_register_orphan(test);
+	orphan_clk = clk_hw_get_clk_kunit(test, &ctx->orphan_hw, __func__);
+	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, orphan_clk);
+	KUNIT_ASSERT_EQ(test, clk_prepare_enable(orphan_clk), 0);
+
+	ret = clk_orphan_parent_enable_register_parent(ctx);
+	if (ret) {
+		clk_disable_unprepare(orphan_clk);
+		KUNIT_ASSERT_EQ(test, ret, 0);
+	}
+
+	KUNIT_EXPECT_PTR_EQ(test, clk_hw_get_parent(&ctx->orphan_hw),
+			    &ctx->parent_ctx.hw);
+	KUNIT_EXPECT_EQ(test, clk_get_rate(orphan_clk), DUMMY_CLOCK_INIT_RATE);
+	KUNIT_EXPECT_TRUE(test, clk_hw_is_prepared(&ctx->parent_ctx.hw));
+	KUNIT_EXPECT_TRUE(test, clk_hw_is_enabled(&ctx->parent_ctx.hw));
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.prepare_count, 1);
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.unprepare_count, 0);
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.enable_count, 1);
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.disable_count, 0);
+
+	clk_disable_unprepare(orphan_clk);
+
+	KUNIT_EXPECT_FALSE(test, clk_hw_is_enabled(&ctx->parent_ctx.hw));
+	KUNIT_EXPECT_FALSE(test, clk_hw_is_prepared(&ctx->parent_ctx.hw));
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.disable_count, 1);
+	KUNIT_EXPECT_EQ(test, ctx->parent_ctx.unprepare_count, 1);
+}
+
+static struct kunit_case clk_orphan_parent_enable_test_cases[] = {
+	KUNIT_CASE(clk_test_orphan_parent_enable_unprepared),
+	KUNIT_CASE(clk_test_orphan_parent_enable_prepared),
+	KUNIT_CASE(clk_test_orphan_parent_enable_prepared_enabled),
+	{}
+};
+
+/*
+ * Test suite for CLK_OPS_PARENT_ENABLE orphan clocks whose parent registers
+ * after the child.
+ */
+static struct kunit_suite clk_orphan_parent_enable_test_suite = {
+	.name = "clk-orphan-parent-enable-test",
+	.test_cases = clk_orphan_parent_enable_test_cases,
+};
+
 /*
  * Test that clk_set_rate_range won't return an error for a valid range
  * and that it will make sure the rate of the clock is within the
@@ -3886,6 +4124,7 @@ kunit_test_suites(
 	&clk_multiple_parents_mux_test_suite,
 	&clk_mux_no_reparent_test_suite,
 	&clk_mux_notifier_test_suite,
+	&clk_orphan_parent_enable_test_suite,
 	&clk_orphan_transparent_multiple_parent_mux_test_suite,
 	&clk_orphan_transparent_single_parent_test_suite,
 	&clk_orphan_two_level_root_last_test_suite,

-- 
2.56.1

