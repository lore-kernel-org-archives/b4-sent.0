From: Yassine Ouamer <yassine.ouamer@proton.me>
Date: Wed, 02 Dec 2026 22:22:31 +0100
Subject: [PATCH 4/4] selftests/hid: test a report longer than its
 descriptor declares
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-hid-bpf-event-buffer-v1-4-53e3b6ce8336@proton.me>
References: <20261202-hid-bpf-event-buffer-v1-0-53e3b6ce8336@proton.me>
In-Reply-To: <20261202-hid-bpf-event-buffer-v1-0-53e3b6ce8336@proton.me>
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-input@vger.kernel.org, bpf@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Yassine Ouamer <yassine.ouamer@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796246553; l=2319;
 i=yassine.ouamer@proton.me; s=20261202; h=from:subject:message-id;
 bh=tH6UBc5MFicb4lpR6aYK8dzEpASYP5Ue+JhdwUXY4sA=;
 b=CF9RihPJBIaO/IVNYTC3TuVgvj+zrGSDGYpKQh+iBNqDfYqxMXiEX7lp5iS03qXTeOt6St2ZD
 bL6oxlUyVM0BlaC1SEtOrC3hBv5cmBTMAbXXYV+yV0/JL4dxrsg574x
X-Developer-Key: i=yassine.ouamer@proton.me; a=ed25519;
 pk=gkJ91ZESe2vybH06g6rhwkRKLj/Uh2p1mvCXczI4azU=
X-Endpoint-Received: by B4 Relay for yassine.ouamer@proton.me/20261202 with auth_id=1727
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Inject a 128-byte report into a device whose longest declared report
is far shorter, with a hid_device_event program attached: the program
must still run, and hidraw must get the report cut to the HID-BPF
buffer. Without "HID: bpf: don't copy a report longer than the device
event buffer", KASAN reports a slab-out-of-bounds write in
dispatch_hid_bpf_device_event() and hidraw gets the whole report.

The bug was found while writing a HID-BPF program for that device; the
analysis, this change and its commit message were written with an AI
coding assistant (Claude, by Anthropic).

Signed-off-by: Yassine Ouamer <yassine.ouamer@proton.me>
---
 tools/testing/selftests/hid/hid_bpf.c | 34 ++++++++++++++++++++++++++++++++++
 1 file changed, 34 insertions(+)

diff --git a/tools/testing/selftests/hid/hid_bpf.c b/tools/testing/selftests/hid/hid_bpf.c
index 568d84e0eeaa..341f74a7d6f2 100644
--- a/tools/testing/selftests/hid/hid_bpf.c
+++ b/tools/testing/selftests/hid/hid_bpf.c
@@ -1083,6 +1083,40 @@ TEST_F(hid_bpf, test_rdesc_fixup_refused_device_event)
 	ASSERT_EQ(buf[2], 47);
 }
 
+/*
+ * A device may send a report longer than its report descriptor declares,
+ * and so longer than the buffer HID-BPF gives its programs: the programs
+ * get what fits, and so does hidraw.
+ */
+TEST_F(hid_bpf, test_device_event_oversized_report)
+{
+	const struct test_program progs[] = {
+		{ .name = "hid_first_event" },
+	};
+	__u8 buf[MAX_BUF_SIZE] = {0};
+	int err;
+
+	LOAD_PROGRAMS(progs);
+
+	/* inject one event, longer than any report the descriptor declares */
+	buf[0] = 1;
+	buf[1] = 42;
+	memset(&buf[3], 0xaa, sizeof(buf) - 3);
+	uhid_send_event(_metadata, &self->hid, buf, sizeof(buf));
+
+	/* check that hid_first_event() was executed */
+	ASSERT_EQ(self->skel->data->callback_check, 42) TH_LOG("callback_check1");
+
+	/* read the data from hidraw: cut to the buffer */
+	memset(buf, 0, sizeof(buf));
+	err = read(self->hidraw_fd, buf, sizeof(buf));
+	ASSERT_GT(err, 0) TH_LOG("read_hidraw");
+	ASSERT_LT(err, sizeof(buf)) TH_LOG("read_hidraw");
+	ASSERT_EQ(buf[0], 1);
+	ASSERT_EQ(buf[2], 47);
+	ASSERT_EQ(buf[err - 1], 0xaa);
+}
+
 static int libbpf_print_fn(enum libbpf_print_level level,
 			   const char *format, va_list args)
 {

-- 
2.53.0

