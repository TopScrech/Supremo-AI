import Foundation

struct ModelCatalog {
    static let featured: [DownloadableModel] = [
        model("Llama 3.2 Instruct 3B Uncensored", url: "https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-uncensored-GGUF", versionPrefix: "Llama-3.2-3B-Instruct-Uncensored", inference: .llama, supportsTools: true),
        model("Llama 3.2 Instruct 3B", url: "https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-GGUF", versionPrefix: "Llama-3.2-3B-Instruct", inference: .llama, supportsTools: true),
        model("Llama 3.2 Instruct 1B", url: "https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF", versionPrefix: "Llama-3.2-1B-Instruct", inference: .llama, supportsTools: true),
        // QAT entries must precede the regular ones, as the first matching file name prefix wins
        model("Gemma 4 E2B QAT Mobile", url: "https://huggingface.co/unsloth/gemma-4-E2B-it-qat-mobile-GGUF", versionPrefix: "gemma-4-E2B-it-qat", inference: .gemma, isReasoning: true, supportsTools: true, projectorFileName: "mmproj-BF16.gguf"),
        model("Gemma 4 E4B QAT Mobile", url: "https://huggingface.co/unsloth/gemma-4-E4B-it-qat-mobile-GGUF", versionPrefix: "gemma-4-E4B-it-qat", inference: .gemma, isReasoning: true, supportsTools: true, projectorFileName: "mmproj-BF16.gguf"),
        model("Gemma 4 E2B Instruct", url: "https://lmstudio.ai/models/google/gemma-4-e2b", sourceURL: "https://huggingface.co/lmstudio-community/gemma-4-E2B-it-GGUF", versionPrefix: "gemma-4-E2B-it", inference: .gemma, isReasoning: true, supportsTools: true, projectorFileName: "mmproj-gemma-4-E2B-it-BF16.gguf"),
        model("Gemma 4 E4B Instruct", url: "https://lmstudio.ai/models/google/gemma-4-e4b", sourceURL: "https://huggingface.co/lmstudio-community/gemma-4-E4B-it-GGUF", versionPrefix: "gemma-4-E4B-it", inference: .gemma, isReasoning: true, supportsTools: true, projectorFileName: "mmproj-gemma-4-E4B-it-BF16.gguf"),
        model("Gemma 3 12B Instruct", url: "https://lmstudio.ai/models/google/gemma-3-12b", sourceURL: "https://huggingface.co/lmstudio-community/gemma-3-12b-it-GGUF", versionPrefix: "gemma-3-12b-it", inference: .gemma, projectorFileName: "mmproj-model-f16.gguf"),
        model("Gemma 3 4B Instruct", url: "https://lmstudio.ai/models/google/gemma-3-4b", sourceURL: "https://huggingface.co/lmstudio-community/gemma-3-4b-it-GGUF", versionPrefix: "gemma-3-4b-it", inference: .gemma, projectorFileName: "mmproj-model-f16.gguf"),
        model("Gemma 3 1B Instruct", url: "https://lmstudio.ai/models/google/gemma-3-1b", sourceURL: "https://huggingface.co/lmstudio-community/gemma-3-1B-it-qat-GGUF", versionPrefix: "gemma-3-1b-it", inference: .gemma),
        model("Qwen3.6 35B A3B", url: "https://huggingface.co/bartowski/Qwen_Qwen3.6-35B-A3B-GGUF", versionPrefix: "Qwen_Qwen3.6-35B-A3B", inference: .qwen, isReasoning: true, supportsTools: true, projectorFileName: "mmproj-Qwen_Qwen3.6-35B-A3B-bf16.gguf"),
        model("Qwen3.5 0.8B", url: "https://huggingface.co/lmstudio-community/Qwen3.5-0.8B-GGUF", versionPrefix: "Qwen3.5-0.8B", inference: .qwen, isReasoning: true, supportsTools: true, projectorFileName: "mmproj-Qwen3.5-0.8B-BF16.gguf"),
        model("Qwen3.5 2B", url: "https://huggingface.co/lmstudio-community/Qwen3.5-2B-GGUF", versionPrefix: "Qwen3.5-2B", inference: .qwen, isReasoning: true, supportsTools: true, projectorFileName: "mmproj-Qwen3.5-2B-BF16.gguf"),
        model("Qwen3.5 4B", url: "https://huggingface.co/lmstudio-community/Qwen3.5-4B-GGUF", versionPrefix: "Qwen3.5-4B", inference: .qwen, isReasoning: true, supportsTools: true, projectorFileName: "mmproj-Qwen3.5-4B-BF16.gguf"),
        model("Qwen3.5 9B", url: "https://lmstudio.ai/models/qwen/qwen3.5-9b", sourceURL: "https://huggingface.co/lmstudio-community/Qwen3.5-9B-GGUF", versionPrefix: "Qwen3.5-9B", inference: .qwen, isReasoning: true, supportsTools: true, projectorFileName: "mmproj-Qwen3.5-9B-BF16.gguf"),
        model("DeepSeek R1 0528 Qwen3 8B", url: "https://huggingface.co/guynich/DeepSeek-R1-0528-Qwen3-8B_Q4_K_M", versionPrefix: "deepseek-r1-0528-qwen3-8b", inference: .deepseek, isReasoning: true),
        model("Nemotron 3 Nano 4B", url: "https://huggingface.co/lmstudio-community/NVIDIA-Nemotron-3-Nano-4B-GGUF", versionPrefix: "NVIDIA-Nemotron-3-Nano-4B", inference: .nemotron, isReasoning: true, supportsTools: true),
        model("LFM2.5 1.2B Instruct", url: "https://huggingface.co/lmstudio-community/LFM2.5-1.2B-Instruct-GGUF", versionPrefix: "LFM2.5-1.2B-Instruct", inference: .lfm2, supportsTools: true),
        model("LFM2.5 2.6B", url: "https://huggingface.co/lmstudio-community/LFM2.5-2.6B-GGUF", versionPrefix: "LFM2.5-2.6B", inference: .lfm2, isReasoning: true, supportsTools: true),
        model("RNJ 1 Instruct", url: "https://huggingface.co/lmstudio-community/rnj-1-instruct-GGUF", versionPrefix: "rnj-1-instruct", inference: .gemma, supportsTools: true),
        model("Ministral 3 3B Instruct", url: "https://huggingface.co/lmstudio-community/Ministral-3-3B-Instruct-2512-GGUF", versionPrefix: "Ministral-3-3B-Instruct-2512", inference: .mistral, supportsTools: true, projectorFileName: "mmproj-Ministral-3-3B-Instruct-2512-F16.gguf"),
        model("Phi-4 Mini Reasoning", url: "https://huggingface.co/lmstudio-community/Phi-4-mini-reasoning-GGUF", versionPrefix: "Phi-4-mini-reasoning", inference: .phi, isReasoning: true),
        model("Phi-4 Reasoning Plus", url: "https://huggingface.co/lmstudio-community/Phi-4-reasoning-plus-GGUF", versionPrefix: "Phi-4-reasoning-plus", inference: .phi, isReasoning: true),
        model("Phi-4", url: "https://huggingface.co/lmstudio-community/phi-4-GGUF", versionPrefix: "phi-4", inference: .phi),
        model("GPT OSS 20B", url: "https://lmstudio.ai/models/openai/gpt-oss-20b", sourceURL: "https://huggingface.co/lmstudio-community/gpt-oss-20b-GGUF", versionPrefix: "gpt-oss-20b", inference: .gptOSS, isReasoning: true, supportsTools: true),
        model("Moondream 2", url: "https://huggingface.co/moondream/moondream2-gguf", versionPrefix: "moondream2-text-model", inference: .moondream, projectorFileName: "moondream2-mmproj-f16.gguf")
    ]
    
    /// Models no longer offered for download, kept to recognize copies that are already on the device
    static let legacy: [DownloadableModel] = [
        model("Gemma 2 9B", url: "https://lmstudio.ai/models/google/gemma-2-9b", sourceURL: "https://huggingface.co/lmstudio-community/gemma-2-9b-it-GGUF", versionPrefix: "gemma-2-9b-it", inference: .gemma),
        model("Gemma 2 2B", url: "https://huggingface.co/guinmoon/LLMFarm_Models", versionPrefix: "gemma 2b_it_v2", inference: .gemma),
        model("NSFW 13B SFT", url: "https://huggingface.co/mzwing/NSFW_13B_sft-GGUF", versionPrefix: "NSFW_13B_sft", inference: .baichuan),
        model("Phi-3.5 mini instruct", url: "https://huggingface.co/bartowski/Phi-3.5-mini-instruct-GGUF", versionPrefix: "Phi-3.5-mini-instruct", inference: .phi),
        model("Bunny 1.0 4B", url: "https://huggingface.co/guinmoon/Bunny-v1_0-4B-GGUF", versionPrefix: "Bunny-v1_0-4B", inference: .llava, projectorFileName: "Bunny-v1.0-4B-mmproj-f16.gguf")
    ]
    
    static func legacyModel(for fileName: String) -> DownloadableModel? {
        legacy.first {
            $0.fileName == fileName || $0.matchesVersionFileName(fileName)
        }
    }
    
    static func model(for fileName: String) -> DownloadableModel? {
        featured.first {
            $0.fileName == fileName || $0.matchesVersionFileName(fileName)
        } ?? legacyModel(for: fileName)
    }
    
    /// The vision file with the given local name
    static func projector(for fileName: String) -> DownloadableModel? {
        (featured + legacy).lazy.compactMap(\.projector).first { $0.fileName == fileName }
    }
    
    private static func model(_ family: String, url: String, sourceURL: String? = nil, versionPrefix: String, inference: InferenceKind, isReasoning: Bool = false, supportsTools: Bool = false, projectorFileName: String? = nil) -> DownloadableModel {
        guard let url = URL(string: url) else {
            preconditionFailure("Invalid model URL")
        }
        
        let sourceURL = sourceURL.map {
            guard let url = URL(string: $0) else {
                preconditionFailure("Invalid source URL")
            }

            return url
        }
        
        var model = DownloadableModel(family, url: url, sourceURL: sourceURL, versionPrefix: versionPrefix, inference: inference)
        model.isReasoning = isReasoning
        model.supportsTools = supportsTools
        model.projectorFileName = projectorFileName
        return model
    }
}
