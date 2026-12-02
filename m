From: Felix Huang <akafelixab@gmail.com>
Date: Tue, 01 Dec 2026 22:17:22 -0500
Subject: [PATCH 2/2] kfifo: add tests for kfifo_avail and full-FIFO
 behavior
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-kfifo-kunit-tests-v1-2-8d2a4ff45ad4@gmail.com>
References: <20261201-kfifo-kunit-tests-v1-0-8d2a4ff45ad4@gmail.com>
In-Reply-To: <20261201-kfifo-kunit-tests-v1-0-8d2a4ff45ad4@gmail.com>
To: linux-kernel@vger.kernel.org, Felix Huang <akafelixab@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796181444; l=3097;
 i=akafelixab@gmail.com; s=20261128; h=from:subject:message-id;
 bh=tf/3GZrY9J4VD2EbDOLQ26TnXkjoeQtMxKvdaguUW8I=;
 b=8U4p0v4+96d9t/ltCQ7yuzBI9oeff8NkwEt5xxHxHXf8kI5VxBlwdP+uEdeR6qNOvzKICsAyQ
 h5M8Ija/xVYDcuovKOTP+EisFQuI7DdV371ZgzfDGBWxjqpU9I5kV3e
X-Developer-Key: i=akafelixab@gmail.com; a=ed25519;
 pk=Axl3BM1UWa+m0/AWcEhRIdIk/WY9FnY4wZkyQn64uVY=
X-Endpoint-Received: by B4 Relay for akafelixab@gmail.com/20261128 with auth_id=1670
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add KUnit tests covering kfifo_avail() and the behavior of a full
FIFO.

Verify that kfifo_avail() reports the remaining writable capacity as
elements are added and removed. Also verify that a full FIFO rejects
further kfifo_put() calls and that reading an element makes space
available again.

Signed-off-by: Felix Huang <akafelixab@gmail.com>
---
 lib/tests/kfifo_kunit.c | 54 +++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 54 insertions(+)

diff --git a/lib/tests/kfifo_kunit.c b/lib/tests/kfifo_kunit.c
index dbef9d2c6..eecc20a67 100644
--- a/lib/tests/kfifo_kunit.c
+++ b/lib/tests/kfifo_kunit.c
@@ -199,6 +199,58 @@ static void kfifo_test_peek_should_not_remove_elements(struct kunit *test)
 	KUNIT_EXPECT_EQ(test, kfifo_len(&my_fifo), 3);
 }
 
+static void kfifo_test_avail_tracks_free_space(struct kunit *test)
+{
+	DEFINE_KFIFO(my_fifo, u8, KFIFO_SIZE);
+
+	KUNIT_EXPECT_EQ(test, kfifo_len(&my_fifo), 0);
+	KUNIT_EXPECT_EQ(test, kfifo_avail(&my_fifo), KFIFO_SIZE);
+	KUNIT_EXPECT_FALSE(test, kfifo_is_full(&my_fifo));
+
+	KUNIT_ASSERT_EQ(test, kfifo_put(&my_fifo, 0), 1);
+
+	KUNIT_EXPECT_EQ(test, kfifo_len(&my_fifo), 1);
+	KUNIT_EXPECT_EQ(test, kfifo_avail(&my_fifo), KFIFO_SIZE - 1);
+	KUNIT_EXPECT_FALSE(test, kfifo_is_full(&my_fifo));
+
+	kfifo_reset(&my_fifo);
+
+	KUNIT_EXPECT_EQ(test, kfifo_len(&my_fifo), 0);
+	KUNIT_EXPECT_EQ(test, kfifo_avail(&my_fifo), KFIFO_SIZE);
+	KUNIT_EXPECT_FALSE(test, kfifo_is_full(&my_fifo));
+}
+
+static void kfifo_test_full_fifo_rejects_put(struct kunit *test)
+{
+	u8 value;
+
+	DEFINE_KFIFO(my_fifo, u8, KFIFO_SIZE);
+
+	for (int i = 0; i < KFIFO_SIZE; i++)
+		kfifo_put(&my_fifo, i);
+
+	KUNIT_EXPECT_EQ(test, kfifo_len(&my_fifo), KFIFO_SIZE);
+	KUNIT_EXPECT_EQ(test, kfifo_avail(&my_fifo), 0);
+	KUNIT_EXPECT_TRUE(test, kfifo_is_full(&my_fifo));
+
+	KUNIT_EXPECT_EQ(test, kfifo_put(&my_fifo, U8_MAX), 0);
+	KUNIT_EXPECT_EQ(test, kfifo_len(&my_fifo), KFIFO_SIZE);
+	KUNIT_EXPECT_EQ(test, kfifo_avail(&my_fifo), 0);
+
+	KUNIT_ASSERT_EQ(test, kfifo_get(&my_fifo, &value), 1);
+	KUNIT_EXPECT_EQ(test, value, 0);
+
+	KUNIT_EXPECT_EQ(test, kfifo_len(&my_fifo), KFIFO_SIZE - 1);
+	KUNIT_EXPECT_EQ(test, kfifo_avail(&my_fifo), 1);
+	KUNIT_EXPECT_FALSE(test, kfifo_is_full(&my_fifo));
+
+	KUNIT_EXPECT_EQ(test, kfifo_put(&my_fifo, U8_MAX), 1);
+
+	KUNIT_EXPECT_EQ(test, kfifo_len(&my_fifo), KFIFO_SIZE);
+	KUNIT_EXPECT_EQ(test, kfifo_avail(&my_fifo), 0);
+	KUNIT_EXPECT_TRUE(test, kfifo_is_full(&my_fifo));
+}
+
 static struct kunit_case kfifo_test_cases[] = {
 	KUNIT_CASE(kfifo_test_reset_should_clear_the_fifo),
 	KUNIT_CASE(kfifo_test_define_should_define_an_empty_fifo),
@@ -210,6 +262,8 @@ static struct kunit_case kfifo_test_cases[] = {
 	KUNIT_CASE(kfifo_test_define_should_equal_declare_init),
 	KUNIT_CASE(kfifo_test_alloc_should_initialize_a_ptr_fifo),
 	KUNIT_CASE(kfifo_test_peek_should_not_remove_elements),
+	KUNIT_CASE(kfifo_test_avail_tracks_free_space),
+	KUNIT_CASE(kfifo_test_full_fifo_rejects_put),
 	{},
 };
 

-- 
2.56.1

