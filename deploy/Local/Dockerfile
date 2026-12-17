# 本機跑起來用：從原始碼建一支程式（PROJECT 是 src/ 底下的資料夾名）；站台另外放向量模型
# 不常變的（向量模型）先準備好，程式最後才放；改了程式只重做放程式那一層，模型照用上一次下載好的
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
ARG PROJECT
WORKDIR /src
COPY . .
RUN dotnet publish "src/${PROJECT}/${PROJECT}.csproj" -c Release -o /app

# 向量模型：EmbeddingGemma 300M 量化版，固定版本並核對檢查碼（與 src/Kunigo/Vector/NOTICE 相同）
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS model
ADD --chmod=644 --checksum=sha256:172efde319fe1542dc41f31be6154910b05b78f7a861c265c4600eec906bd6d8 \
    https://huggingface.co/onnx-community/embeddinggemma-300m-ONNX/resolve/5090578d9565bb06545b4552f76e6bc2c93e4a66/onnx/model_quantized.onnx /model/model_quantized.onnx
ADD --chmod=644 --checksum=sha256:705626e28e4c23c82ade34566b4197d97f534c12275fa406dfb71e9937d388c0 \
    https://huggingface.co/onnx-community/embeddinggemma-300m-ONNX/resolve/5090578d9565bb06545b4552f76e6bc2c93e4a66/onnx/model_quantized.onnx_data /model/model_quantized.onnx_data
ADD --chmod=644 --checksum=sha256:1299c11d7cf632ef3b4e11937501358ada021bbdf7c47638d13c0ee982f2e79c \
    https://huggingface.co/onnx-community/embeddinggemma-300m-ONNX/resolve/5090578d9565bb06545b4552f76e6bc2c93e4a66/tokenizer.model /model/tokenizer.model

# 背景程式：MailJob、EdgeJob
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS job
ARG PROJECT
WORKDIR /app
COPY --from=build /app .
ENV PROGRAM=${PROJECT}.dll
ENTRYPOINT ["sh", "-c", "exec dotnet \"$PROGRAM\""]

# 站台：先放向量模型，再放程式
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS site
ARG PROJECT
WORKDIR /app
COPY --from=model /model/ /app/Vector/
COPY --from=build /app .
ENV PROGRAM=${PROJECT}.dll
ENV ASPNETCORE_URLS=http://+:8080
EXPOSE 8080
ENTRYPOINT ["sh", "-c", "exec dotnet \"$PROGRAM\""]
