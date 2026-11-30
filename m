From: Binoy Ravindran <binoy@vt.edu>
Subject: [PATCH v2 0/2] objtool/klp: Copy constant pool entries for local
 labels
Date: Mon, 30 Nov 2026 18:50:36 -0500
Message-Id: <20261130-objtool-klp-cst-v2-0-2718c17fca37@vt.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAMwLDmsC/3WNwQ6CMBAFf4Xs2TVtxQKe/A/DAcoiRUJJWxoN6
 b9L8exxknnzNnBkNTm4ZRtYCtppM+8gThmooZmfhLrbGQQTknNRoGlHb8yEr2lB5TxeL43IWV7
 0jCrYV4ulXr+P4qP+sVvbkZRPmWQM2nljP8dl4Mn7Xw8cOXaKVy0rVSkLeQ/+TN0KdYzxCyZrs
 p+9AAAA
X-Change-ID: 20261127-objtool-klp-cst-53a24047f0e9
To: Josh Poimboeuf <jpoimboe@kernel.org>, 
 Peter Zijlstra <peterz@infradead.org>, Song Liu <song@kernel.org>, 
 Nathan Chancellor <nathan@kernel.org>, 
 Nick Desaulniers <ndesaulniers@google.com>, 
 Bill Wendling <morbo@google.com>, Justin Stitt <justinstitt@google.com>
Cc: Joe Lawrence <joe.lawrence@redhat.com>, linux-kernel@vger.kernel.org, 
 llvm@lists.linux.dev, Binoy Ravindran <binoy@vt.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796082649; l=1734;
 i=binoy@vt.edu; s=20261123; h=from:subject:message-id;
 bh=0dTaL35XT2RiJMusiM4h/MVFWHcDHnjosCK27zIvPAw=;
 b=VcLjNQgB4Re2+yiE3hIDAyJlQvogcxzVKJJ6AxPbT8LSPCK9skRAtdEBBFMUd7U3ngNpDeo/C
 sjyz5OwoU3xDPK7iNOTn267C/F6w+ljze30UTRLevKjYOoODoEc4HUx
X-Developer-Key: i=binoy@vt.edu; a=ed25519;
 pk=4cNdKPHP0InmhK/9bb7Tm2ZMUXUvLGfw1pmVt5b98fA=
X-Endpoint-Received: by B4 Relay for binoy@vt.edu/20261123 with auth_id=1622
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A small problem in __clone_symbol(): a .LC label in a .rodata.cst*
pool has no size, so its constant is never copied into the livepatch
module, and the patched function reads whatever bytes follow. Patch 1
fixes it. Details and the three affected modules are in that patch.

Patch 2 adds a test to tools/objtool/tests, as Joe suggested. With
patch 1's change to klp-diff.c reverted it fails, and with the change
in place it passes, under gcc 12.2.0 and clang 14.0.6. The whole suite
passes under both compilers.

One thing I noticed while running the suite: with a gcc built with
--enable-default-pie, as Debian's is, -mnop-mcount is rejected,
preflight falls back to objtool's mcount, and every gcc test that
needs an ftrace call site fails with "no ftrace call site, can't
patch". CC="gcc -fno-PIE -fcf-protection=none" avoids it. The kernel
always builds with -fno-PIE, so FIXTURE_CFLAGS might want it as well.
I can send a patch for that if it is useful.

---
Changes in v2:
- Add a test for the fix (Joe).
- Add Joe's Acked-by to patch 1.
- Link to v1: https://patch.msgid.link/20261127-objtool-klp-cst-v1-1-dc19b08c8676@vt.edu

---
Binoy Ravindran (2):
      objtool/klp: Copy constant pool entries for local labels
      objtool/klp: Add test for constant pool labels

 tools/objtool/klp-diff.c                           | 15 +++-
 .../objtool/tests/generic/fixtures/constant_pool.c | 31 ++++++++
 tools/objtool/tests/generic/test-constant-pool.sh  | 91 ++++++++++++++++++++++
 3 files changed, 135 insertions(+), 2 deletions(-)
---
base-commit: b99a5337da3c847db216476d645b69acd714c3ba
change-id: 20261127-objtool-klp-cst-53a24047f0e9

Best regards,
--  
Binoy Ravindran <binoy@vt.edu>

