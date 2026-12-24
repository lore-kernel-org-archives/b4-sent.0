From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 24 Dec 2026 18:06:01 +0200
Subject: [PATCH v2 5/5] regmap: kunit: Test the cache after failed raw
 writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-regmap-drop-failed-write-v2-5-aa7db536fabd@ahmedabdelfattah.dev>
References: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
In-Reply-To: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
To: Mark Brown <broonie@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>
Cc: Johan Hovold <johan@kernel.org>, driver-core@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798128370; l=11884;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=M4XuF2HMdpEouyy++9Vk7yj7QeqWQT77BM8xwJnbrlc=;
 b=jd1e7kv5NYUdn/jFBFJu6w29VzUtzRlw5iIvlvYIy4Y7jQlQDX71SUnTHDsTHmeGfb3qLdLZL
 y3atrNaPkxjAi0lfjB3AdMCAFVb3oCp7DvYTbJjeOtJXJv7AjPKnY1J
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Teach the raw RAM regmap to fail writes to a given register and to refuse
gather writes, like most I2C adapters do. Use this to check that a failed
raw write drops exactly the registers that did not reach the device:

- raw_write_error does single and block writes, with and without gather
  writes;

- raw_ranges_write_error does the same for paged registers. It fails a
  write in the window, each part of a write that crosses into the next
  page, and the page selection.

REGCACHE_FLAT is left out, it cannot drop registers.

Also add raw_ranges_noinc_write, which does a noinc write that has more
values than there are registers left in the window.

Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 drivers/base/regmap/internal.h       |   5 +
 drivers/base/regmap/regmap-kunit.c   | 206 +++++++++++++++++++++++++++++++++++
 drivers/base/regmap/regmap-raw-ram.c |  25 ++++-
 3 files changed, 230 insertions(+), 6 deletions(-)

diff --git a/drivers/base/regmap/internal.h b/drivers/base/regmap/internal.h
index 6a7efb10127b..7e377ddc787e 100644
--- a/drivers/base/regmap/internal.h
+++ b/drivers/base/regmap/internal.h
@@ -340,6 +340,11 @@ struct regmap_ram_data {
 	bool *written;
 	enum regmap_endian reg_endian;
 	bool (*noinc_reg)(struct regmap_ram_data *data, unsigned int reg);
+
+	/* Raw access only */
+	bool no_gather;			/* Refuse gather writes */
+	int write_err;			/* Fail writes that start at... */
+	unsigned int write_err_reg;	/* ...this register */
 };
 
 /*
diff --git a/drivers/base/regmap/regmap-kunit.c b/drivers/base/regmap/regmap-kunit.c
index 03fce20730a6..3705233f225a 100644
--- a/drivers/base/regmap/regmap-kunit.c
+++ b/drivers/base/regmap/regmap-kunit.c
@@ -1865,6 +1865,17 @@ static const struct regmap_test_param raw_cache_types_list[] = {
 
 KUNIT_ARRAY_PARAM(raw_test_cache_types, raw_cache_types_list, param_to_desc);
 
+static const struct regmap_test_param raw_sparse_cache_types_list[] = {
+	{ .cache = REGCACHE_FLAT_S, .val_endian = REGMAP_ENDIAN_LITTLE },
+	{ .cache = REGCACHE_FLAT_S, .val_endian = REGMAP_ENDIAN_BIG },
+	{ .cache = REGCACHE_RBTREE, .val_endian = REGMAP_ENDIAN_LITTLE },
+	{ .cache = REGCACHE_RBTREE, .val_endian = REGMAP_ENDIAN_BIG },
+	{ .cache = REGCACHE_MAPLE,  .val_endian = REGMAP_ENDIAN_LITTLE },
+	{ .cache = REGCACHE_MAPLE,  .val_endian = REGMAP_ENDIAN_BIG },
+};
+
+KUNIT_ARRAY_PARAM(raw_test_sparse_cache_types, raw_sparse_cache_types_list, param_to_desc);
+
 static const struct regmap_config raw_regmap_config = {
 	.max_register = BLOCK_TEST_SIZE,
 
@@ -2168,6 +2179,55 @@ static void raw_noinc_write(struct kunit *test)
 	KUNIT_ASSERT_EQ(test, val_test, val);
 }
 
+static void raw_write_error(struct kunit *test)
+{
+	struct regmap *map;
+	struct regmap_config config;
+	struct regmap_ram_data *data;
+	u16 *hw_buf;
+	u16 val[3];
+	unsigned int rval;
+	int count, i;
+
+	config = raw_regmap_config;
+
+	map = gen_raw_regmap(test, &config, &data);
+	KUNIT_ASSERT_FALSE(test, IS_ERR(map));
+	if (IS_ERR(map))
+		return;
+
+	hw_buf = (u16 *)data->vals;
+	data->write_err_reg = 2;
+
+	/* Go through single and block writes, with and without gather */
+	for (count = 1; count <= ARRAY_SIZE(val); count++) {
+		for (i = 0; i < 2; i++) {
+			int reg;
+
+			data->no_gather = i;
+			get_changed_bytes(&hw_buf[2], val, count * sizeof(u16));
+
+			data->write_err = -EIO;
+			KUNIT_EXPECT_EQ(test, -EIO,
+					regmap_raw_write(map, 2, val,
+							 count * sizeof(u16)));
+			data->write_err = 0;
+
+			/*
+			 * We should read back the old values, and only the
+			 * registers of the failed write should hit the device.
+			 */
+			for (reg = 0; reg <= config.max_register; reg++) {
+				data->read[reg] = false;
+				KUNIT_EXPECT_EQ(test, 0, regmap_read(map, reg, &rval));
+				KUNIT_EXPECT_EQ(test, config.reg_defaults[reg].def, rval);
+				KUNIT_EXPECT_EQ(test, data->read[reg],
+						reg >= 2 && reg < 2 + count);
+			}
+		}
+	}
+}
+
 static void raw_sync(struct kunit *test)
 {
 	struct regmap *map;
@@ -2313,6 +2373,149 @@ struct test_init_limits_data {
 	size_t read_sizes[TEST_INIT_LIMITS_REGS];
 };
 
+/* Check whether reads of a block in test_range come from the device */
+static void expect_range_uncached(struct kunit *test, struct regmap *map,
+				  struct regmap_ram_data *data,
+				  unsigned int offset, unsigned int count,
+				  bool uncached)
+{
+	unsigned int hw_reg, val;
+	unsigned int i;
+
+	for (i = offset; i < offset + count; i++) {
+		hw_reg = test_range.window_start + i % test_range.window_len;
+
+		data->read[hw_reg] = false;
+		KUNIT_EXPECT_EQ(test, 0, regmap_read(map, test_range.range_min + i, &val));
+		KUNIT_EXPECT_EQ(test, data->read[hw_reg], uncached);
+	}
+}
+
+static bool test_range_noinc_reg(struct device *dev, unsigned int reg)
+{
+	return reg == test_range.range_min + 8;
+}
+
+static bool test_range_noinc_volatile(struct device *dev, unsigned int reg)
+{
+	return test_range_noinc_reg(dev, reg) ||
+		test_range_window_volatile(dev, reg);
+}
+
+static bool ram_range_noinc_reg(struct regmap_ram_data *data, unsigned int reg)
+{
+	return reg == test_range.window_start + 8;
+}
+
+static void raw_ranges_noinc_write(struct kunit *test)
+{
+	struct regmap *map;
+	struct regmap_config config;
+	struct regmap_ram_data *data;
+	const unsigned int noinc_reg = test_range.range_min + 8;
+	const unsigned int next_page = test_range.range_min + test_range.window_len;
+	unsigned int rval, last;
+	u16 val[4];
+	int i;
+
+	config = raw_regmap_config;
+	config.volatile_reg = test_range_noinc_volatile;
+	config.writeable_noinc_reg = test_range_noinc_reg;
+	config.ranges = &test_range;
+	config.num_ranges = 1;
+	config.max_register = test_range.range_max;
+
+	map = gen_raw_regmap(test, &config, &data);
+	KUNIT_ASSERT_FALSE(test, IS_ERR(map));
+	if (IS_ERR(map))
+		return;
+
+	data->noinc_reg = ram_range_noinc_reg;
+
+	for (i = 0; i < ARRAY_SIZE(val); i++)
+		KUNIT_EXPECT_EQ(test, 0, regmap_write(map, next_page + i, i));
+
+	/* Write more values than there are registers left in the window */
+	get_random_bytes(val, sizeof(val));
+	KUNIT_EXPECT_EQ(test, 0, regmap_noinc_write(map, noinc_reg, val, sizeof(val)));
+
+	/* The registers on the next page should be untouched, */
+	for (i = 0; i < ARRAY_SIZE(val); i++) {
+		KUNIT_EXPECT_EQ(test, 0, regmap_read(map, next_page + i, &rval));
+		KUNIT_EXPECT_EQ(test, i, rval);
+	}
+
+	/* on the device too */
+	regcache_cache_bypass(map, true);
+	for (i = 0; i < ARRAY_SIZE(val); i++) {
+		KUNIT_EXPECT_EQ(test, 0, regmap_read(map, next_page + i, &rval));
+		KUNIT_EXPECT_EQ(test, i, rval);
+	}
+	regcache_cache_bypass(map, false);
+
+	/* We should read back the last value written */
+	if (config.val_format_endian == REGMAP_ENDIAN_BIG)
+		last = be16_to_cpu(val[ARRAY_SIZE(val) - 1]);
+	else
+		last = le16_to_cpu(val[ARRAY_SIZE(val) - 1]);
+	KUNIT_EXPECT_EQ(test, 0, regmap_read(map, noinc_reg, &rval));
+	KUNIT_EXPECT_EQ(test, last, rval);
+}
+
+static void raw_ranges_write_error(struct kunit *test)
+{
+	struct regmap *map;
+	struct regmap_config config;
+	struct regmap_ram_data *data;
+	u16 val[4];
+
+	config = raw_regmap_config;
+	config.volatile_reg = test_range_window_volatile;
+	config.ranges = &test_range;
+	config.num_ranges = 1;
+	config.max_register = test_range.range_max;
+
+	map = gen_raw_regmap(test, &config, &data);
+	KUNIT_ASSERT_FALSE(test, IS_ERR(map));
+	if (IS_ERR(map))
+		return;
+
+	get_random_bytes(val, sizeof(val));
+	data->write_err = -EIO;
+
+	/* Fail a write in the window */
+	data->write_err_reg = test_range.window_start + 2;
+	KUNIT_EXPECT_EQ(test, -EIO, regmap_raw_write(map, test_range.range_min + 2,
+						     val, sizeof(val)));
+	expect_range_uncached(test, map, data, 0, 2, false);
+	expect_range_uncached(test, map, data, 2, 4, true);
+	expect_range_uncached(test, map, data, 6, 2, false);
+
+	/* Fail the first part of a write that crosses into the next page */
+	data->write_err_reg = test_range.window_start + 8;
+	KUNIT_EXPECT_EQ(test, -EIO, regmap_raw_write(map, test_range.range_min + 8,
+						     val, sizeof(val)));
+	expect_range_uncached(test, map, data, 8, 4, true);
+	expect_range_uncached(test, map, data, 12, 2, false);
+
+	/* Fail only the second part, the first one did reach the device */
+	data->write_err_reg = test_range.window_start;
+	KUNIT_EXPECT_EQ(test, -EIO, regmap_raw_write(map, test_range.range_min + 8,
+						     val, sizeof(val)));
+	expect_range_uncached(test, map, data, 8, 2, false);
+	expect_range_uncached(test, map, data, 10, 2, true);
+	expect_range_uncached(test, map, data, 12, 2, false);
+
+	/* Fail to select the page */
+	data->write_err_reg = test_range.selector_reg;
+	KUNIT_EXPECT_EQ(test, -EIO, regmap_raw_write(map, test_range.range_min + 2,
+						     val, sizeof(val)));
+	data->write_err = 0;
+	expect_range_uncached(test, map, data, 0, 2, false);
+	expect_range_uncached(test, map, data, 2, 4, true);
+	expect_range_uncached(test, map, data, 6, 2, false);
+}
+
 static void test_init_limits_bus_init_limits(void *context,
 					     const struct regmap_config *config,
 					     size_t *max_raw_read,
@@ -2438,8 +2641,11 @@ static struct kunit_case regmap_test_cases[] = {
 	KUNIT_CASE_PARAM(raw_write_wider_than_val_bits, raw_test_types_gen_params),
 	KUNIT_CASE_PARAM(raw_write, raw_test_types_gen_params),
 	KUNIT_CASE_PARAM(raw_noinc_write, raw_test_types_gen_params),
+	KUNIT_CASE_PARAM(raw_write_error, raw_test_sparse_cache_types_gen_params),
 	KUNIT_CASE_PARAM(raw_sync, raw_test_cache_types_gen_params),
 	KUNIT_CASE_PARAM(raw_ranges, raw_test_cache_types_gen_params),
+	KUNIT_CASE_PARAM(raw_ranges_noinc_write, raw_test_types_gen_params),
+	KUNIT_CASE_PARAM(raw_ranges_write_error, raw_test_sparse_cache_types_gen_params),
 	KUNIT_CASE(test_init_limits),
 	{}
 };
diff --git a/drivers/base/regmap/regmap-raw-ram.c b/drivers/base/regmap/regmap-raw-ram.c
index c63c464549f9..7cfac5b8b767 100644
--- a/drivers/base/regmap/regmap-raw-ram.c
+++ b/drivers/base/regmap/regmap-raw-ram.c
@@ -29,11 +29,10 @@ static unsigned int decode_reg(struct regmap_ram_data *data, const void *reg)
 	return decode - data->base_reg;
 }
 
-static int regmap_raw_ram_gather_write(void *context,
-				       const void *reg, size_t reg_len,
-				       const void *val, size_t val_len)
+static int regmap_raw_ram_do_write(struct regmap_ram_data *data,
+				   const void *reg, size_t reg_len,
+				   const void *val, size_t val_len)
 {
-	struct regmap_ram_data *data = context;
 	unsigned int r;
 	u16 *our_buf = (u16 *)data->vals;
 	int i;
@@ -44,6 +43,9 @@ static int regmap_raw_ram_gather_write(void *context,
 		return -EINVAL;
 
 	r = decode_reg(data, reg);
+	if (data->write_err && r == data->write_err_reg)
+		return data->write_err;
+
 	if (data->noinc_reg && data->noinc_reg(data, r)) {
 		memcpy(&our_buf[r], val + val_len - 2, 2);
 		data->written[r] = true;
@@ -57,10 +59,21 @@ static int regmap_raw_ram_gather_write(void *context,
 	return 0;
 }
 
+static int regmap_raw_ram_gather_write(void *context,
+				       const void *reg, size_t reg_len,
+				       const void *val, size_t val_len)
+{
+	struct regmap_ram_data *data = context;
+
+	if (data->no_gather)
+		return -ENOTSUPP;
+
+	return regmap_raw_ram_do_write(data, reg, reg_len, val, val_len);
+}
+
 static int regmap_raw_ram_write(void *context, const void *data, size_t count)
 {
-	return regmap_raw_ram_gather_write(context, data, 2,
-					   data + 2, count - 2);
+	return regmap_raw_ram_do_write(context, data, 2, data + 2, count - 2);
 }
 
 static int regmap_raw_ram_read(void *context,

-- 
2.55.0

