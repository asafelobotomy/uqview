// LD_PRELOAD for held.sh: holds each open of a file named *held* while the file $HOLD exists, the
// way an on-access virus scanner does.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static void hold(const char *path)
{
    const char *flag = getenv("HOLD");
    while (path && flag && strstr(path, "held") && access(flag, F_OK) == 0)
        usleep(50000);
}

#define OPEN(name)                                                    \
    int name(const char *path, int flags, ...)                        \
    {                                                                 \
        static int (*real)(const char *, int, ...);                   \
        if (!real)                                                    \
            real = (int (*)(const char *, int, ...))dlsym(RTLD_NEXT, #name); \
        va_list a;                                                    \
        va_start(a, flags);                                           \
        int mode = va_arg(a, int);                                    \
        va_end(a);                                                    \
        hold(path);                                                   \
        return real(path, flags, mode);                               \
    }
OPEN(open)
OPEN(open64)

#define OPENAT(name)                                                  \
    int name(int dir, const char *path, int flags, ...)               \
    {                                                                 \
        static int (*real)(int, const char *, int, ...);              \
        if (!real)                                                    \
            real = (int (*)(int, const char *, int, ...))dlsym(RTLD_NEXT, #name); \
        va_list a;                                                    \
        va_start(a, flags);                                           \
        int mode = va_arg(a, int);                                    \
        va_end(a);                                                    \
        hold(path);                                                   \
        return real(dir, path, flags, mode);                          \
    }
OPENAT(openat)
OPENAT(openat64)
