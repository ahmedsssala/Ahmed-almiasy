#include "MawjBridge.h"
#include <stdatomic.h>
#include <stdlib.h>
#include <pthread.h>
struct MawjToken { atomic_int cancelled; pthread_mutex_t lock; pthread_cond_t changed; int paused; };
MawjToken *mawj_token_create(void) {
    MawjToken *token=calloc(1,sizeof(MawjToken));
    if(token) {
        atomic_init(&token->cancelled,0);
        if(pthread_mutex_init(&token->lock,NULL)) { free(token); return NULL; }
        if(pthread_cond_init(&token->changed,NULL)) { pthread_mutex_destroy(&token->lock); free(token); return NULL; }
    }
    return token;
}
void mawj_token_cancel(MawjToken *token) {
    if(!token) return;
    atomic_store(&token->cancelled,1);
    pthread_mutex_lock(&token->lock);
    token->paused=0;
    pthread_cond_broadcast(&token->changed);
    pthread_mutex_unlock(&token->lock);
}
void mawj_token_set_paused(MawjToken *token,int paused) {
    if(!token) return;
    pthread_mutex_lock(&token->lock);
    token->paused=paused && !atomic_load(&token->cancelled);
    if(!token->paused) pthread_cond_broadcast(&token->changed);
    pthread_mutex_unlock(&token->lock);
}
int mawj_wait_if_paused(MawjToken *token) {
    if(!token) return 0;
    pthread_mutex_lock(&token->lock);
    while(token->paused && !atomic_load(&token->cancelled)) pthread_cond_wait(&token->changed,&token->lock);
    int cancelled=atomic_load(&token->cancelled);
    pthread_mutex_unlock(&token->lock);
    return cancelled;
}
void mawj_token_free(MawjToken *token) {
    if(!token) return;
    pthread_cond_destroy(&token->changed);
    pthread_mutex_destroy(&token->lock);
    free(token);
}
void mawj_free(void *pointer) { free(pointer); }
int mawj_is_cancelled(MawjToken *token) { return token && atomic_load(&token->cancelled); }
