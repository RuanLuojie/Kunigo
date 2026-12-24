namespace Kunigo.EdgeJob.Connection;

/// <summary>輪流：讓換新權杖的那一刻沒有別的請求在用舊的那一把，舊的在換好的瞬間就失效</summary>
public class Turn
{
    /// <summary>同時幾個：最多幾個請求一起用同一把權杖</summary>
    private const int Seats = 8;

    /// <summary>位子：一個請求佔一個，換新權杖時佔全部</summary>
    private readonly SemaphoreSlim seats = new(Seats, Seats);

    /// <summary>一起用：送一個請求時佔一個位子</summary>
    public Task<IDisposable> ShareAsync(CancellationToken cancellationToken) => TakeAsync(1, cancellationToken);

    /// <summary>自己用：換新權杖時佔全部的位子</summary>
    public Task<IDisposable> AloneAsync(CancellationToken cancellationToken) => TakeAsync(Seats, cancellationToken);

    /// <summary>佔位子：等到有幾個位子</summary>
    private async Task<IDisposable> TakeAsync(int count, CancellationToken cancellationToken)
    {
        var held = new Held(seats);
        try
        {
            while (held.Count < count)
            {
                await seats.WaitAsync(cancellationToken);
                held.Count++;
            }
        }
        catch
        {
            held.Dispose();
            throw;
        }

        return held;
    }

    /// <summary>佔著的位子：用完還回去</summary>
    private sealed class Held(SemaphoreSlim seats) : IDisposable
    {
        /// <summary>幾個：佔了幾個位子</summary>
        public int Count { get; set; }

        /// <summary>還位子：讓下一個用</summary>
        public void Dispose()
        {
            if (Count > 0)
            {
                seats.Release(Count);
                Count = 0;
            }
        }
    }
}
