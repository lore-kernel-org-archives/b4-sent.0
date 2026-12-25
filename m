From: moongomon <moongomon@proton.me>
Date: Thu, 24 Dec 2026 22:41:32 -0800
Subject: [PATCH RFC 4/5] tools/accounting/delaytop: read comm without a
 stdio stream
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-delaytop-full-scan-v1-4-382b64f85d05@proton.me>
References: <20261224-delaytop-full-scan-v1-0-382b64f85d05@proton.me>
In-Reply-To: <20261224-delaytop-full-scan-v1-0-382b64f85d05@proton.me>
To: Andrew Morton <akpm@linux-foundation.org>, 
 Wang Yaxin <wang.yaxin@zte.com.cn>, Fan Yu <fan.yu9@zte.com.cn>
Cc: linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798180889; l=2261;
 i=moongomon@proton.me; s=moongomon; h=from:subject:message-id;
 bh=WZ2BWP7unzpcghgSXavylBPv7cyF9OVRObwDKGH1XsQ=;
 b=fq2cCaIF1HdpKAZM1IIGHdhAIX/aQbl+8satQ1X4gagXTI4nsh2Vr0jDdcLgvOTYboo9VT4ai
 j4Rd1jxLGJNAuTEuUo7ZX8L7J+Ib8TuC2/s1lJQNh6SpG1o5zdhhpCh
X-Developer-Key: i=moongomon@proton.me; a=ed25519;
 pk=i7+pRzIcoe7nyAa7gS+ISDSXTIMydkvbEziZ7A9ZhlY=
X-Endpoint-Received: by B4 Relay for moongomon@proton.me/moongomon with auth_id=1976
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When successive tasks keep improving on the cutoff, delaytop
still opens a comm file for each one. On glibc 2.39, reading
one short name with fgets() also cost a file status query for
each stream.

Use open() and read() to get at most TASK_COMM_LEN - 1 bytes.
Stop at the first newline as before, including a newline at the
start of the name. Continue after short reads and close the file
on both success and failure.

On x86-64 with glibc 2.39, 20000 reads of the same process's
comm took 112 ms of CPU time with stdio and 88 ms with read()
(medians of 11 runs per build). This isolates the name lookup
and does not measure a full refresh. Tests covered empty, long
and multiline names.

OpenAI Codex investigated the cost of reading names, drafted and
reviewed this change, tested it and prepared this message.

Signed-off-by: moongomon <moongomon@proton.me>
---
 tools/accounting/delaytop.c | 37 +++++++++++++++++++++++++------------
 1 file changed, 25 insertions(+), 12 deletions(-)

diff --git a/tools/accounting/delaytop.c b/tools/accounting/delaytop.c
index c584e70e..58cc4dc7 100644
--- a/tools/accounting/delaytop.c
+++ b/tools/accounting/delaytop.c
@@ -687,26 +687,39 @@ static int read_psi_stats(void)
 static int read_comm(int pid, char *comm_buf, size_t buf_size)
 {
 	char path[64];
+	size_t used = 0;
 	int ret = -1;
-	size_t len;
-	FILE *fp;
+	int fd;
 
 	snprintf(path, sizeof(path), "/proc/%d/comm", pid);
-	fp = fopen(path, "r");
-	if (!fp) {
+	fd = open(path, O_RDONLY);
+	if (fd < 0) {
 		fprintf(stderr, "Failed to open comm file /proc/%d/comm\n", pid);
-		return ret;
+		return -1;
 	}
 
-	if (fgets(comm_buf, buf_size, fp)) {
-		len = strlen(comm_buf);
-		if (len > 0 && comm_buf[len - 1] == '\n')
-			comm_buf[len - 1] = '\0';
+	while (used < buf_size - 1) {
+		ssize_t n = read(fd, comm_buf + used, buf_size - 1 - used);
+		char *newline;
+
+		if (n < 0)
+			goto out;
+		if (!n)
+			break;
+		newline = memchr(comm_buf + used, '\n', n);
+		if (newline) {
+			*newline = '\0';
+			ret = 0;
+			goto out;
+		}
+		used += n;
+	}
+	if (used) {
+		comm_buf[used] = '\0';
 		ret = 0;
 	}
-
-	fclose(fp);
-
+out:
+	close(fd);
 	return ret;
 }
 

-- 
2.43.0

