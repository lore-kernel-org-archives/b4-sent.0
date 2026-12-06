From: Patrick Fischer <admin@tsv-stahl-riesa.de>
Date: Mon, 07 Dec 2026 00:19:43 +0100
Subject: [PATCH 2/2] Input: tests - add input_mt_assign_slots() tests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-upstream-input-mt-assign-slots-v1-2-00bda65d2e0b@tsv-stahl-riesa.de>
References: <20261207-upstream-input-mt-assign-slots-v1-0-00bda65d2e0b@tsv-stahl-riesa.de>
In-Reply-To: <20261207-upstream-input-mt-assign-slots-v1-0-00bda65d2e0b@tsv-stahl-riesa.de>
To: Henrik Rydberg <rydberg@bitmath.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Hans de Goede <hansg@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Patrick Fischer <admin@tsv-stahl-riesa.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796599185; l=4548;
 i=admin@tsv-stahl-riesa.de; s=20261020; h=from:subject:message-id;
 bh=Qkaccy46hRqtYiknnFwqYmqQcUtTFXrHysOS9EiqT8o=;
 b=EEhJl7KysEHKfnMw1iM3m4vjgWcMN/6T/IQx3JbhTNg1o5QXrIvzRAVFGKJLsLo5MN4QtXZo9
 IT+NdR33nOFBDelyDk395BHlFBHja5iaTygutTeHL0/d8OUcImdwH3q
X-Developer-Key: i=admin@tsv-stahl-riesa.de; a=ed25519;
 pk=D+v6EloYcEY9PIUHFyTM5sqcGIU/fIXzLUdkR8vjAtk=
X-Endpoint-Received: by B4 Relay for admin@tsv-stahl-riesa.de/20261020 with auth_id=1251
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a KUnit suite "input_mt" for the in-kernel slot assignment:

- one position within dmax of two active slots goes to the nearer slot,
  with the nearer slot first and second in the slot array;
- two positions near two active slots keep their slots.

Without the previous commit the first case assigns the position to
slot 1 although slot 0 is nearer.

Signed-off-by: Patrick Fischer <admin@tsv-stahl-riesa.de>
---
Tool use: the tests and this message were drafted with Claude Code
(Anthropic) and reviewed by me.
---
 drivers/input/tests/input_test.c | 102 ++++++++++++++++++++++++++++++++++++++-
 1 file changed, 101 insertions(+), 1 deletion(-)

diff --git a/drivers/input/tests/input_test.c b/drivers/input/tests/input_test.c
index b8c8f04c041b..98e951248eba 100644
--- a/drivers/input/tests/input_test.c
+++ b/drivers/input/tests/input_test.c
@@ -7,6 +7,7 @@
 
 #include <linux/delay.h>
 #include <linux/input.h>
+#include <linux/input/mt.h>
 
 #include <kunit/device.h>
 #include <kunit/test.h>
@@ -210,7 +211,106 @@ static struct kunit_suite input_test_suite = {
 	.test_cases = input_tests,
 };
 
-kunit_test_suite(input_test_suite);
+static void input_test_mt_release(void *input_dev)
+{
+	input_unregister_device(input_dev);
+}
+
+/* A registered device with two tracked slots on a 1024 x 1024 surface */
+static struct input_dev *input_test_mt_device(struct kunit *test)
+{
+	struct input_dev *input_dev;
+	int ret;
+
+	input_dev = input_allocate_device();
+	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, input_dev);
+
+	input_dev->name = "Test MT device";
+	input_dev->id.bustype = BUS_VIRTUAL;
+	input_set_abs_params(input_dev, ABS_MT_POSITION_X, 0, 1023, 0, 0);
+	input_set_abs_params(input_dev, ABS_MT_POSITION_Y, 0, 1023, 0, 0);
+
+	ret = input_mt_init_slots(input_dev, 2, INPUT_MT_DIRECT | INPUT_MT_TRACK);
+	if (ret) {
+		input_free_device(input_dev);
+		KUNIT_FAIL_AND_ABORT(test, "MT init failed: %d", ret);
+	}
+
+	ret = input_register_device(input_dev);
+	if (ret) {
+		input_free_device(input_dev);
+		KUNIT_FAIL_AND_ABORT(test, "Register device failed: %d", ret);
+	}
+
+	ret = kunit_add_action_or_reset(test, input_test_mt_release, input_dev);
+	KUNIT_ASSERT_EQ(test, ret, 0);
+
+	return input_dev;
+}
+
+static void input_test_mt_contact(struct input_dev *input_dev, int slot,
+				  int x, int y)
+{
+	input_mt_slot(input_dev, slot);
+	input_mt_report_slot_state(input_dev, MT_TOOL_FINGER, true);
+	input_report_abs(input_dev, ABS_MT_POSITION_X, x);
+	input_report_abs(input_dev, ABS_MT_POSITION_Y, y);
+}
+
+/*
+ * One position, two active slots within dmax of it: the position goes to
+ * the nearer slot, whichever comes first in the slot array.
+ */
+static void input_test_mt_assign_nearest(struct kunit *test)
+{
+	static const int near[] = { 0, 1 };
+	struct input_mt_pos pos = { .x = 102, .y = 101 };
+
+	for (int i = 0; i < ARRAY_SIZE(near); i++) {
+		struct input_dev *input_dev = input_test_mt_device(test);
+		int slot = -1;
+
+		input_test_mt_contact(input_dev, near[i], 100, 100);
+		input_test_mt_contact(input_dev, 1 - near[i], 180, 180);
+		input_sync(input_dev);
+
+		KUNIT_EXPECT_EQ(test, input_mt_assign_slots(input_dev, &slot,
+							    &pos, 1, 160), 0);
+		KUNIT_EXPECT_EQ_MSG(test, slot, near[i],
+				    "nearer slot %d, assigned %d", near[i], slot);
+	}
+}
+
+/* Two positions, each near one of two active slots: each keeps its slot */
+static void input_test_mt_assign_pairs(struct kunit *test)
+{
+	struct input_dev *input_dev = input_test_mt_device(test);
+	struct input_mt_pos pos[] = { { .x = 503, .y = 498 },
+				      { .x = 102, .y = 101 } };
+	int slots[2] = { -1, -1 };
+
+	input_test_mt_contact(input_dev, 0, 100, 100);
+	input_test_mt_contact(input_dev, 1, 500, 500);
+	input_sync(input_dev);
+
+	KUNIT_EXPECT_EQ(test, input_mt_assign_slots(input_dev, slots, pos,
+						    ARRAY_SIZE(pos), 160), 0);
+	KUNIT_EXPECT_EQ(test, slots[0], 1);
+	KUNIT_EXPECT_EQ(test, slots[1], 0);
+}
+
+static struct kunit_case input_mt_tests[] = {
+	KUNIT_CASE(input_test_mt_assign_nearest),
+	KUNIT_CASE(input_test_mt_assign_pairs),
+	{ /* sentinel */ }
+};
+
+static struct kunit_suite input_mt_test_suite = {
+	.name = "input_mt",
+	.test_cases = input_mt_tests,
+};
+
+kunit_test_suites(&input_test_suite, &input_mt_test_suite);
 
 MODULE_AUTHOR("Javier Martinez Canillas <javierm@redhat.com>");
 MODULE_DESCRIPTION("KUnit test for the input core");

-- 
2.56.1

