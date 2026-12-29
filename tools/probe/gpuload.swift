// gpuload <seconds>: keeps the GPU busy in short bursts, then exits. Also exits if its parent goes away.
import Foundation
import Metal

let seconds = min(Double(CommandLine.arguments.dropFirst().first ?? "") ?? 0, 600)
let source = """
#include <metal_stdlib>
using namespace metal;
kernel void burn(device float *out [[buffer(0)]], uint id [[thread_position_in_grid]]) {
  float4 a = float4(id, id + 1, id + 2, id + 3) * 1e-6;
  for (int i = 0; i < 1500; i++) a = fma(a, a.yzwx, float4(0.31, 0.17, 0.23, 0.11)) * 0.7;
  out[id] = a.x + a.y + a.z + a.w;
}
"""
let device = MTLCreateSystemDefaultDevice()!
let queue = device.makeCommandQueue()!
let library = try device.makeLibrary(source: source, options: nil)
let pipeline = try device.makeComputePipelineState(function: library.makeFunction(name: "burn")!)
let count = 1 << 20
let buffer = device.makeBuffer(length: count * 4, options: .storageModePrivate)!
let end = Date().addingTimeInterval(seconds)
let parent = getppid()
let slots = DispatchSemaphore(value: 2)
while Date() < end && getppid() == parent {
  slots.wait()
  let commands = queue.makeCommandBuffer()!
  let encoder = commands.makeComputeCommandEncoder()!
  encoder.setComputePipelineState(pipeline)
  encoder.setBuffer(buffer, offset: 0, index: 0)
  encoder.dispatchThreads(MTLSize(width: count, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: pipeline.maxTotalThreadsPerThreadgroup, height: 1, depth: 1))
  encoder.endEncoding()
  commands.addCompletedHandler { _ in slots.signal() }
  commands.commit()
}
slots.wait(); slots.wait()
slots.signal(); slots.signal()
