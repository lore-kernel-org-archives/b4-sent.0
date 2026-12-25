From: moongomon <moongomon@proton.me>
Date: Thu, 24 Dec 2026 22:41:33 -0800
Subject: [PATCH RFC 5/5] tools/accounting/delaytop: reuse the sender PID
 for netlink requests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-delaytop-full-scan-v1-5-382b64f85d05@proton.me>
References: <20261224-delaytop-full-scan-v1-0-382b64f85d05@proton.me>
In-Reply-To: <20261224-delaytop-full-scan-v1-0-382b64f85d05@proton.me>
To: Andrew Morton <akpm@linux-foundation.org>, 
 Wang Yaxin <wang.yaxin@zte.com.cn>, Fan Yu <fan.yu9@zte.com.cn>
Cc: linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798180889; l=3752;
 i=moongomon@proton.me; s=moongomon; h=from:subject:message-id;
 bh=DFT+1kQSSqD1dlYLKd2NX1K12HtocGAVjP/3tCsCrCo=;
 b=JQDb/FEFIM82oG/dYewk9USKSy2w/f/K+jE9QBSKSpA3XS/qZlGcpR6NmigyLI/6linqSjaNj
 9J7GBvO74t+CuSjN+Ee8/zqIhEno7iXoYrq2532ysK+ZEMpdLXv21Wb
X-Developer-Key: i=moongomon@proton.me; a=ed25519;
 pk=i7+pRzIcoe7nyAa7gS+ISDSXTIMydkvbEziZ7A9ZhlY=
X-Endpoint-Received: by B4 Relay for moongomon@proton.me/moongomon with auth_id=1976
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

All three send_cmd() callers pass getpid() as the sender PID.
In a system-wide scan that can add a system call for each task,
including tasks whose names we no longer need.

Save the PID once during socket setup and use it in send_cmd().
The reader does not fork. Keep the existing nlmsg_pid value for
family lookup, task and cgroup requests.

In a glibc 2.39 trace with one cgroup and one PID, the number of
getpid() calls went from three to one. The same reader still sent
three requests. A Linux 7.0 guest test also checked the sender
field on every request during full scans.

OpenAI Codex profiled the request path, wrote and reviewed this
change, ran the tests and drafted this message.

Signed-off-by: moongomon <moongomon@proton.me>
---
 tools/accounting/delaytop.c | 23 ++++++++++++-----------
 1 file changed, 12 insertions(+), 11 deletions(-)

diff --git a/tools/accounting/delaytop.c b/tools/accounting/delaytop.c
index 58cc4dc7..9c437975 100644
--- a/tools/accounting/delaytop.c
+++ b/tools/accounting/delaytop.c
@@ -210,6 +210,7 @@ static int sort_selected;
 /* Netlink socket variables */
 static int nl_sd = -1;
 static int family_id;
+static pid_t self_pid;
 
 /* Set terminal to non-canonical mode for q-to-quit */
 static struct termios orig_termios;
@@ -473,9 +474,8 @@ static int create_nl_socket(void)
 }
 
 /* Send a command via netlink */
-static int send_cmd(int sd, __u16 nlmsg_type, __u32 nlmsg_pid,
-			 __u8 genl_cmd, __u16 nla_type,
-			 void *nla_data, int nla_len)
+static int send_cmd(int sd, __u16 nlmsg_type, __u8 genl_cmd,
+		    __u16 nla_type, void *nla_data, int nla_len)
 {
 	struct sockaddr_nl nladdr;
 	struct nlattr *na;
@@ -492,7 +492,7 @@ static int send_cmd(int sd, __u16 nlmsg_type, __u32 nlmsg_pid,
 	msg.n.nlmsg_type = nlmsg_type;
 	msg.n.nlmsg_flags = NLM_F_REQUEST;
 	msg.n.nlmsg_seq = 0;
-	msg.n.nlmsg_pid = nlmsg_pid;
+	msg.n.nlmsg_pid = self_pid;
 	msg.g.cmd = genl_cmd;
 	msg.g.version = 0x1;
 	na = (struct nlattr *) GENLMSG_DATA(&msg);
@@ -532,9 +532,9 @@ static int get_family_id(int sd)
 
 	strncpy(name, TASKSTATS_GENL_NAME, sizeof(name) - 1);
 	name[sizeof(name) - 1] = '\0';
-	rc = send_cmd(sd, GENL_ID_CTRL, getpid(), CTRL_CMD_GETFAMILY,
-			CTRL_ATTR_FAMILY_NAME, (void *)name,
-			strlen(TASKSTATS_GENL_NAME)+1);
+	rc = send_cmd(sd, GENL_ID_CTRL, CTRL_CMD_GETFAMILY,
+		      CTRL_ATTR_FAMILY_NAME, (void *)name,
+		      strlen(TASKSTATS_GENL_NAME) + 1);
 	if (rc < 0) {
 		fprintf(stderr, "Failed to send cmd for family id\n");
 		return 0;
@@ -738,8 +738,8 @@ static bool fetch_and_fill_task_info(int pid)
 	int rc;
 
 	/* Send request for task stats */
-	if (send_cmd(nl_sd, family_id, getpid(), TASKSTATS_CMD_GET,
-				 TASKSTATS_CMD_ATTR_PID, &pid, sizeof(pid)) < 0) {
+	if (send_cmd(nl_sd, family_id, TASKSTATS_CMD_GET,
+		     TASKSTATS_CMD_ATTR_PID, &pid, sizeof(pid)) < 0) {
 		fprintf(stderr, "Failed to send request for task stats\n");
 		return false;
 	}
@@ -1064,8 +1064,8 @@ static void get_container_stats(void)
 	}
 
 	/* Send request for container stats */
-	if (send_cmd(nl_sd, family_id, getpid(), CGROUPSTATS_CMD_GET,
-				CGROUPSTATS_CMD_ATTR_FD, &cfd, sizeof(__u32)) < 0) {
+	if (send_cmd(nl_sd, family_id, CGROUPSTATS_CMD_GET,
+		     CGROUPSTATS_CMD_ATTR_FD, &cfd, sizeof(__u32)) < 0) {
 		fprintf(stderr, "Failed to send request for container stats\n");
 		close(cfd);
 		return;
@@ -1343,6 +1343,7 @@ int main(int argc, char **argv)
 	remaining = cfg.output_one_time ? 1 : cfg.iterations;
 
 	/* Setup netlink socket */
+	self_pid = getpid();
 	nl_sd = create_nl_socket();
 	if (nl_sd < 0) {
 		fprintf(stderr, "Error creating netlink socket\n");

-- 
2.43.0

