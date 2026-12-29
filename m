From: David Zhuang <i@dz.ax>
Subject: [PATCH 0/2] io_uring/net: fix MSG_WAITALL receives with MSG_PEEK
 or MSG_TRUNC
Date: Mon, 28 Dec 2026 23:25:51 -0700
Message-Id: <20261228-iouring-waitall-v1-0-102f3c6ab40c@dz.ax>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAG9SM2sC/yXMTQqAIBBA4avErBPMKKyrRAuzySbEQvuD6O5ZL
 b/FexcE9IQB6uQCjzsFml1EliagR+UMMuqjQXBRZkJIRvPmyRl2KFqVtUxyrUteSVXkEmK1eBz
 o/I5N+zts3YR6fTdw3w+uSWSccwAAAA==
X-Change-ID: 20261228-iouring-waitall-80cc6098a538
To: Jens Axboe <axboe@kernel.dk>
Cc: io-uring@vger.kernel.org, David Zhuang <i@dz.ax>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798525566; l=2920; i=i@dz.ax;
 s=20261229; h=from:subject:message-id;
 bh=1Yvc2AoNIO0E2s7wfEclUTxN8j9eeyBb3zlQ1Xft0dI=;
 b=0gFIb4QBs3zoEbZRzkood3cjRDStuP5zKui/muJ82YPs7y9AwoLE+kbDdxkjk9Em462S9BeqQ
 MGgog1kIwxvAqtfFjR79Pc36kNEvWONYweJ8IM5TfHzZlEQo6nCwgG5
X-Developer-Key: i=i@dz.ax; a=ed25519;
 pk=TtanTREq5cWOG+6e8sZXtulzH2BkVckrxTxQ7i9Wna4=
X-Endpoint-Received: by B4 Relay for i@dz.ax/20261229 with auth_id=2033
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a MSG_WAITALL receive on a stream socket comes up short, io_uring
retries it to get the rest. This goes wrong with two other flags:

 - MSG_PEEK: the retry peeks at the same data again and appends it. The
   request returns bytes that were never sent. (patch 1)
 - MSG_TRUNC on TCP and MPTCP: the retry asks for the full length again.
   It discards too much data and may never complete. (patch 2)

Example with an 8 byte IORING_OP_RECV on TCP. "AAAA" is queued, "BBBB" (for
MSG_PEEK) or "BBBBCC" (for MSG_TRUNC) follows 50 ms later:

               recv(2)            before                 after
  MSG_PEEK     8 AAAABBBB         8 AAAAAAAA             4 AAAA
  MSG_TRUNC    8, leaves 2 bytes  hangs, leaves 0 bytes  8, leaves 2 bytes

With patch 1 a peek can return less than recv(2) does on TCP, where
recv(2) waits for the full length. Polling can't wait for that, because
the socket is already readable. A short peek is what recv(2) returns on
AF_UNIX, and links fail as for any short MSG_WAITALL receive. If you would
rather have it wait, for example by going to io-wq, I can look into that.

I don't know of an application that uses either combination of flags.

Tested on x86-64 in a KVM guest, on the base commit with and without the
series, with KASAN and PROVE_LOCKING enabled:

 - The two reproducers fail on the base in 3 out of 3 runs and pass with
   the series in 3 out of 3.
 - A local test compares recvmsg(2) with IORING_OP_RECV and
   IORING_OP_RECVMSG on TCP, MPTCP, AF_UNIX and AF_VSOCK: inline,
   IOSQE_ASYNC, poll first, provided and registered buffers. MSG_WAITALL
   without the two flags still collects data across sends, and so do peeks
   with SO_PEEK_OFF set.
 - The recv and send tests of liburing that I ran, recv-msgall* among them,
   give the same results with and without the series.
 - No KASAN, lockdep or other kernel warnings.

Not tested: other architectures, kTLS, SMC and older kernels.

Not fixed here: a bundle receive with MSG_PEEK also returns the same data
twice, with or without MSG_WAITALL. That is the retry in io_recv_finish(),
not the one changed here. I can send a separate patch.

I can turn the reproducers into liburing tests if that is useful.

Use of tools: AI coding assistants (Claude Code among them) were used to
find the problems, to write the reproducers, both patches, the changelogs
and this cover letter, and to build and test the kernels as described above.

Signed-off-by: David Zhuang <i@dz.ax>
---
David Zhuang (2):
      io_uring/net: don't retry MSG_WAITALL receives with MSG_PEEK
      io_uring/net: fix MSG_WAITALL retry of receives with MSG_TRUNC

 io_uring/net.c | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)
---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261228-iouring-waitall-80cc6098a538

Best regards,
--  
David Zhuang <i@dz.ax>

