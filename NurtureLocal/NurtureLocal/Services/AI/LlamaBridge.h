//
//  LlamaBridge.h
//  NurtureLocal
//
//  C bridging header for llama.cpp integration
//  This header exposes the llama.cpp C API to Swift
//

#ifndef LlamaBridge_h
#define LlamaBridge_h

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

// MARK: - Opaque Types
typedef struct llama_model llama_model;
typedef struct llama_context llama_context;
typedef int32_t llama_token;
typedef int32_t llama_pos;
typedef int32_t llama_seq_id;

// MARK: - Token Data
typedef struct llama_token_data {
    llama_token id;
    float logit;
    float p;
} llama_token_data;

typedef struct llama_token_data_array {
    llama_token_data *data;
    size_t size;
    bool sorted;
} llama_token_data_array;

// MARK: - Batch
typedef struct llama_batch {
    int32_t n_tokens;
    llama_token *token;
    float *embd;
    llama_pos *pos;
    int32_t *n_seq_id;
    llama_seq_id **seq_id;
    int8_t *logits;
} llama_batch;

// MARK: - Model Parameters
typedef struct llama_model_params {
    int32_t n_gpu_layers;
    int32_t main_gpu;
    const float *tensor_split;
    void (*progress_callback)(float progress, void *ctx);
    void *progress_callback_user_data;
    bool vocab_only;
    bool use_mmap;
    bool use_mlock;
} llama_model_params;

// MARK: - Context Parameters
typedef struct llama_context_params {
    uint32_t seed;
    uint32_t n_ctx;
    uint32_t n_batch;
    uint32_t n_threads;
    uint32_t n_threads_batch;
    int8_t rope_scaling_type;
    float rope_freq_base;
    float rope_freq_scale;
    float yarn_ext_factor;
    float yarn_attn_factor;
    float yarn_beta_fast;
    float yarn_beta_slow;
    uint32_t yarn_orig_ctx;
    bool mul_mat_q;
    bool logits_all;
    bool embedding;
    bool offload_kqv;
} llama_context_params;

// MARK: - Backend Functions
void llama_backend_init(void);
void llama_backend_free(void);

// MARK: - Model Functions
llama_model_params llama_model_default_params(void);
llama_model *llama_load_model_from_file(const char *path_model, llama_model_params params);
void llama_free_model(llama_model *model);

// MARK: - Context Functions
llama_context_params llama_context_default_params(void);
llama_context *llama_new_context_with_model(llama_model *model, llama_context_params params);
void llama_free(llama_context *ctx);

// MARK: - Model Info
int32_t llama_n_vocab(const llama_model *model);
int32_t llama_n_ctx(const llama_context *ctx);
int32_t llama_n_ctx_train(const llama_model *model);
int32_t llama_n_embd(const llama_model *model);

// MARK: - Special Tokens
llama_token llama_token_bos(const llama_model *model);
llama_token llama_token_eos(const llama_model *model);
llama_token llama_token_nl(const llama_model *model);

// MARK: - Tokenization
int32_t llama_tokenize(
    const llama_model *model,
    const char *text,
    int32_t text_len,
    llama_token *tokens,
    int32_t n_max_tokens,
    bool add_bos,
    bool special
);

int32_t llama_token_to_piece(
    const llama_model *model,
    llama_token token,
    char *buf,
    int32_t length,
    int32_t lstrip,
    bool special
);

// MARK: - Batch Functions
llama_batch llama_batch_init(int32_t n_tokens, int32_t embd, int32_t n_seq_max);
void llama_batch_free(llama_batch batch);
void llama_batch_clear(llama_batch *batch);
void llama_batch_add(
    llama_batch *batch,
    llama_token token,
    llama_pos pos,
    llama_seq_id *seq_ids,
    size_t n_seq_ids,
    bool logits
);

// MARK: - KV Cache
void llama_kv_cache_clear(llama_context *ctx);

// MARK: - Decode
int32_t llama_decode(llama_context *ctx, llama_batch batch);

// MARK: - Logits
float *llama_get_logits(llama_context *ctx);
float *llama_get_logits_ith(llama_context *ctx, int32_t i);

// MARK: - Sampling
void llama_sample_repetition_penalties(
    llama_context *ctx,
    llama_token_data_array *candidates,
    const llama_token *last_tokens,
    size_t penalty_last_n,
    float penalty_repeat,
    float penalty_freq,
    float penalty_present
);

void llama_sample_top_k(
    llama_context *ctx,
    llama_token_data_array *candidates,
    int32_t k,
    size_t min_keep
);

void llama_sample_top_p(
    llama_context *ctx,
    llama_token_data_array *candidates,
    float p,
    size_t min_keep
);

void llama_sample_temp(
    llama_context *ctx,
    llama_token_data_array *candidates,
    float temp
);

llama_token llama_sample_token(
    llama_context *ctx,
    llama_token_data_array *candidates
);

llama_token llama_sample_token_greedy(
    llama_context *ctx,
    llama_token_data_array *candidates
);

#ifdef __cplusplus
}
#endif

#endif /* LlamaBridge_h */
