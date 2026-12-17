namespace Kunigo.Security.Audit;

/// <summary>寫出去的時候順便數位元組：其他照原本的出口做</summary>
/// <param name="inner">原本的出口</param>
public class CountingStream(Stream inner) : Stream
{
    /// <summary>到目前寫了幾個位元組</summary>
    public long Written { get; private set; }

    /// <inheritdoc />
    public override bool CanRead => false;

    /// <inheritdoc />
    public override bool CanSeek => false;

    /// <inheritdoc />
    public override bool CanWrite => true;

    /// <inheritdoc />
    public override long Length => throw new NotSupportedException();

    /// <inheritdoc />
    public override long Position { get => throw new NotSupportedException(); set => throw new NotSupportedException(); }

    /// <inheritdoc />
    public override void Flush() => inner.Flush();

    /// <inheritdoc />
    public override Task FlushAsync(CancellationToken cancellationToken) => inner.FlushAsync(cancellationToken);

    /// <inheritdoc />
    public override int Read(byte[] buffer, int offset, int count) => throw new NotSupportedException();

    /// <inheritdoc />
    public override long Seek(long offset, SeekOrigin origin) => throw new NotSupportedException();

    /// <inheritdoc />
    public override void SetLength(long value) => throw new NotSupportedException();

    /// <summary>寫出去，數進去</summary>
    /// <param name="buffer">內容</param>
    /// <param name="offset">從哪裡開始</param>
    /// <param name="count">幾個位元組</param>
    public override void Write(byte[] buffer, int offset, int count)
    {
        inner.Write(buffer, offset, count);
        Written += count;
    }

    /// <summary>寫出去，數進去</summary>
    /// <param name="buffer">內容</param>
    /// <param name="cancellationToken">取消</param>
    public override async ValueTask WriteAsync(ReadOnlyMemory<byte> buffer, CancellationToken cancellationToken = default)
    {
        await inner.WriteAsync(buffer, cancellationToken);
        Written += buffer.Length;
    }

    /// <summary>寫出去，數進去</summary>
    /// <param name="buffer">內容</param>
    /// <param name="offset">從哪裡開始</param>
    /// <param name="count">幾個位元組</param>
    /// <param name="cancellationToken">取消</param>
    public override Task WriteAsync(byte[] buffer, int offset, int count, CancellationToken cancellationToken) =>
        WriteAsync(buffer.AsMemory(offset, count), cancellationToken).AsTask();
}
