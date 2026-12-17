# 正式機從 release 建網站的映像檔：建置檔由 GitHub Actions 用 dotnet publish 建好放在 out/release/Kunigo/Server/，這裡只包執行環境，不帶原始碼。
# 不常變的（向量模型）放前面，每一版都會變的程式放最後；程式改了只重做最後一層，模型照用上一次建好的
FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app

# 向量模型：EmbeddingGemma 300M 量化版，固定版本並核對檢查碼（與 Vector/NOTICE 相同），放在設定 Vector:ModelPath 指的資料夾
ADD --chmod=644 --checksum=sha256:172efde319fe1542dc41f31be6154910b05b78f7a861c265c4600eec906bd6d8 \
    https://huggingface.co/onnx-community/embeddinggemma-300m-ONNX/resolve/5090578d9565bb06545b4552f76e6bc2c93e4a66/onnx/model_quantized.onnx /app/Vector/model_quantized.onnx
ADD --chmod=644 --checksum=sha256:705626e28e4c23c82ade34566b4197d97f534c12275fa406dfb71e9937d388c0 \
    https://huggingface.co/onnx-community/embeddinggemma-300m-ONNX/resolve/5090578d9565bb06545b4552f76e6bc2c93e4a66/onnx/model_quantized.onnx_data /app/Vector/model_quantized.onnx_data
ADD --chmod=644 --checksum=sha256:1299c11d7cf632ef3b4e11937501358ada021bbdf7c47638d13c0ee982f2e79c \
    https://huggingface.co/onnx-community/embeddinggemma-300m-ONNX/resolve/5090578d9565bb06545b4552f76e6bc2c93e4a66/tokenizer.model /app/Vector/tokenizer.model

COPY out/release/Kunigo/Server/ .

# 官方映像已內建非 root 的 app 使用者（APP_UID），不另建帳號。
USER $APP_UID

ENV ASPNETCORE_URLS=http://+:8080
EXPOSE 8080

ENTRYPOINT ["dotnet", "Kunigo.dll"]
