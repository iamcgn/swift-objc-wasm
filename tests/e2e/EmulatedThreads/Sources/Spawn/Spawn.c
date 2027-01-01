#include <pthread.h>
#include <stddef.h>
#include "Spawn.h"

static void *nothing(void *arg) { return arg; }

int spawn_and_join(void) {
  pthread_t thread;
  int result = pthread_create(&thread, NULL, nothing, NULL);
  if (result == 0) pthread_join(thread, NULL);
  return result;
}
