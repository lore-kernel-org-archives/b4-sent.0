From: Prateekshit Jaiswal <prateekshitjaiswal73@gmail.com>
Date: Tue, 15 Dec 2026 14:06:56 +0530
Subject: [PATCH net] selftest: af_unix: Fix race in so_peek_off
 two_chunks_overlap_blocking.
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-af_unix-peek-off-race-v1-1-5d14e02dbf74@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MWwqDMBBG4a3IPDtgpl5KtyJFgvmjgxAlsSKIe
 2/w8Xs456KEqEj0KS6KODTpGjJMWdA42zCB1WWTVNIaMQ1bP/yCnrwBC6/ec7QjWLp3/ZKmap1
 zlNstwuv5fHsK2Ol733/LsJXvbAAAAA==
X-Change-ID: 20261215-af_unix-peek-off-race-278432506ddd
To: Kuniyuki Iwashima <kuniyu@google.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: netdev@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Prateekshit Jaiswal <prateekshitjaiswal73@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797323823; l=3827;
 i=prateekshitjaiswal73@gmail.com; s=20261107; h=from:subject:message-id;
 bh=d5hlNe07bzalcZzG+Vwwt6N3dfDq5DBy9xZeAUy2fGg=;
 b=lNXjGXrTjhqolnoDVgABXIXJMX9MYhwNNyouHXMVQjMXaCl/f3HEgv1fBEKae6lUM993h5HG2
 WFOk42Q/2PHAKqPmOtBp3wphVIobBAxiKiCdYyN6AX0a2VQ4mdfycGO
X-Developer-Key: i=prateekshitjaiswal73@gmail.com; a=ed25519;
 pk=Z9QqjsqOUk3AvD5zQ8B+Kufufuvk9wEO7eT9m1nMJdo=
X-Endpoint-Received: by B4 Relay for prateekshitjaiswal73@gmail.com/20261107 with auth_id=1445
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

two_chunks_overlap_blocking fails intermittently in netdev CI
(about 7% of vmksft-net runs):

  so_peek_off.c:197:two_chunks_overlap_blocking:Expected 'aa' == 'aabbbb'.

The test forks a child to send "bbbb" after 1 ms, then peeks the
remaining "aa" of the first chunk. usleep() does not order the
two processes: if the parent is delayed by more than 1 ms, the
child's send lands first. SOCK_STREAM has no message boundary
and fills the peek buffer from whatever is already queued, so
the remaining "aa" peek returns "aabbbb". SOCK_DGRAM and
SOCK_SEQPACKET stop at the skb boundary and are not affected.

Move the remaining "aa" peek and the SO_PEEK_OFF check before
the second fork. The child then cannot exist until that peek has
returned, so "bbbb" cannot already be queued. The later "bbbb"
peek still exercises the blocking path: SO_PEEK_OFF is already 4,
at the end of the first skb, so recv normally has to wait for the
child's send.

A kernel that wrongly waited at the "aa" peek would now stall
up to the 5 s SO_RCVTIMEO instead of failing, because nothing
sends more data until that peek returns.

The failure was observed in netdev CI. It was confirmed on an
unmodified test under cgroup CPU throttling (cpu.max 1000/100000),
which produced 6/100 stream failures. Inserting usleep(2000)
before the racy peek (a modification of the test) made the stream
variant fail every time.

After the fix, the throttled loop is 0/100, the same injected
delay at the old window and after the second fork is 0/30 on
every variant, and the full so_peek_off run is 15/15.

The problem was found with the help of an AI coding assistant
(Claude Code); I wrote the change and have reviewed and
tested the result.

Fixes: e1bb28bf13f4 ("selftest: af_unix: Add test for SO_PEEK_OFF.")
Signed-off-by: Prateekshit Jaiswal <prateekshitjaiswal73@gmail.com>
---
Reproducer for the unmodified test (the stream variant failed 2 to 6
of 100 runs here, depending on the run; needs root for the cgroup):

  gcc -O2 -D_GNU_SOURCE -I tools/testing/selftests -o so_peek_off \
      tools/testing/selftests/net/af_unix/so_peek_off.c
  mkdir /sys/fs/cgroup/spo
  echo +cpu > /sys/fs/cgroup/cgroup.subtree_control
  echo "1000 100000" > /sys/fs/cgroup/spo/cpu.max
  echo $$ > /sys/fs/cgroup/spo/cgroup.procs
  for i in $(seq 100); do
      ./so_peek_off -r so_peek_off.stream.two_chunks_overlap_blocking \
          >/dev/null 2>&1 || echo fail
  done | wc -l

Ordinary CPU contention (busy loops pinned to the same CPU) did not
reproduce it; the throttling stalls the process the way an overloaded
CI VM does.
---
 tools/testing/selftests/net/af_unix/so_peek_off.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/tools/testing/selftests/net/af_unix/so_peek_off.c b/tools/testing/selftests/net/af_unix/so_peek_off.c
index f6466a717f49..bb8048bc53c3 100644
--- a/tools/testing/selftests/net/af_unix/so_peek_off.c
+++ b/tools/testing/selftests/net/af_unix/so_peek_off.c
@@ -188,15 +188,15 @@ TEST_F(so_peek_off, two_chunks_overlap_blocking)
 	recveq(self->fd[1], "aa", 2, MSG_PEEK);
 	peekoffeq(self->fd[1], 2);
 
+	/* Even SOCK_STREAM does not wait if at least one byte is read. */
+	recveq(self->fd[1], "aa", 100, MSG_PEEK);
+	peekoffeq(self->fd[1], 4);
+
 	async {
 		usleep(1000);
 		sendeq(self->fd[0], "bbbb", 0);
 	}
 
-	/* Even SOCK_STREAM does not wait if at least one byte is read. */
-	recveq(self->fd[1], "aa", 100, MSG_PEEK);
-	peekoffeq(self->fd[1], 4);
-
 	recveq(self->fd[1], "bbbb", 100, MSG_PEEK);
 	peekoffeq(self->fd[1], 8);
 

---
base-commit: ef3e21c61baa74e39a49b75318bd4541562ec43f
change-id: 20261215-af_unix-peek-off-race-278432506ddd

Best regards,
-- 
Prateekshit Jaiswal <prateekshitjaiswal73@gmail.com>

