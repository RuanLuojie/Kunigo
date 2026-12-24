namespace Kunigo.Security.Audit;

/// <summary>計數回應串流：讓請求紀錄知道回應送出幾個位元組</summary>
public class CountingStream(Stream inner) : Stream
{
    /// <summary>已送位元組：到目前送出幾個位元組</summary>
    public long Written { get; private set; }

    /// <summary>可讀：不能讀，只用來送出回應</summary>
    public override bool CanRead => false;

    /// <summary>可跳：不能跳位置</summary>
    public override bool CanSeek => false;

    /// <summary>可寫：用來送出回應</summary>
    public override bool CanWrite => true;

    /// <summary>長度：不提供</summary>
    public override long Length => throw new NotSupportedException();

    /// <summary>位置：不提供</summary>
    public override long Position { get => throw new NotSupportedException(); set => throw new NotSupportedException(); }

    /// <summary>清出：把緩衝的送出去</summary>
    public override void Flush() => inner.Flush();

    /// <summary>清出：把緩衝的送出去</summary>
    public override Task FlushAsync(CancellationToken cancellationToken) => inner.FlushAsync(cancellationToken);

    /// <summary>讀：不提供</summary>
    public override int Read(byte[] buffer, int offset, int count) => throw new NotSupportedException();

    /// <summary>跳位置：不提供</summary>
    public override long Seek(long offset, SeekOrigin origin) => throw new NotSupportedException();

    /// <summary>設長度：不提供</summary>
    public override void SetLength(long value) => throw new NotSupportedException();

    /// <summary>送出：送出回應並數位元組</summary>
    public override void Write(byte[] buffer, int offset, int count)
    {
        inner.Write(buffer, offset, count);
        Written += count;
    }

    /// <summary>送出：送出回應並數位元組</summary>
    public override async ValueTask WriteAsync(ReadOnlyMemory<byte> buffer, CancellationToken cancellationToken = default)
    {
        await inner.WriteAsync(buffer, cancellationToken);
        Written += buffer.Length;
    }

    /// <summary>送出：送出回應並數位元組</summary>
    public override Task WriteAsync(byte[] buffer, int offset, int count, CancellationToken cancellationToken) =>
        WriteAsync(buffer.AsMemory(offset, count), cancellationToken).AsTask();
}
