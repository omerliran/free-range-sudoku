import Foundation
import Testing
@testable import SudokuKit

@Suite struct EngineTests {
    @Test func geometry() {
        #expect(Board.units.count == 27)
        #expect(Board.peers.allSatisfy { $0.count == 20 })
        #expect(Board.units[18 + 4] == [30, 31, 32, 39, 40, 41, 48, 49, 50])
        #expect((0..<81).allSatisfy { Board.units[18 + Board.box($0)].contains($0) })
    }

    @Test func parsing() {
        let text = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"
        #expect(Grid(text)?.string == text)
        #expect(Grid(text.replacingOccurrences(of: "0", with: "."))?.string == text)
        #expect(Grid("123") == nil)
        #expect(Grid(text + "1") == nil)
        #expect(Grid(String(repeating: "x", count: 81)) == nil)
    }

    @Test func bruteForce() {
        let g = Grid("530070000600195000098000060800060003400803001700020006060000280000419005000080079")!
        #expect(BruteForce.solve(g)?.string == "534678912672195348198342567859761423426853791713924856961537284287419635345286179")
        #expect(BruteForce.countSolutions(Grid()) == 2)
        var bad = g
        bad[2] = 5
        #expect(BruteForce.countSolutions(bad) == 0)
    }

    @Test(arguments: Difficulty.allCases)
    func generatedPuzzlesAreFair(_ d: Difficulty) {
        for seed in 0..<12 as Range<UInt64> {
            let p = Generator.puzzle(d, seed: seed)
            #expect(BruteForce.solve(p.clues) == p.solution)
            #expect(LogicSolver.rate(p.clues)?.difficulty == d)
            if d == .starter { continue }
            #expect((0..<81).allSatisfy { (p.clues[$0] == 0) == (p.clues[80 - $0] == 0) }, "clues are symmetrical")
        }
        #expect(Generator.puzzle(d, seed: 7) == Generator.puzzle(d, seed: 7))
    }

    @Test func starterHasOneBlankPerUnit() {
        for seed in 0..<200 as Range<UInt64> {
            let p = Generator.puzzle(.starter, seed: seed)
            #expect(Board.units.allSatisfy { $0.count { p.clues[$0] == 0 } == 1 })
            #expect(BruteForce.solve(p.clues) == p.solution)
        }
    }

    /// Runs every technique on every position of real solves. None may contradict the answer.
    @Test(arguments: [Difficulty.hard, .expert, .master])
    func everyDeductionIsTrue(_ d: Difficulty) {
        for seed in 100..<120 as Range<UInt64> {
            let p = Generator.puzzle(d, seed: seed)
            var s = LogicSolver(p.clues)
            while let next = s.nextStep() {
                for t in Technique.allCases {
                    guard let step = s.find(t) else { continue }
                    #expect(step.technique == t)
                    #expect(!step.placements.isEmpty || !step.eliminations.isEmpty)
                    #expect(step.placements.allSatisfy { p.solution[$0.cell] == $0.digit }, "\(t) in \(p.clues.string)")
                    #expect(step.eliminations.allSatisfy { p.solution[$0.cell] != $0.digit && s.cands[$0.cell].has($0.digit) }, "\(t) in \(p.clues.string)")
                }
                s.apply(next)
            }
            #expect(s.grid == p.solution)
        }
    }

    @Test func importing() {
        let good = Generator.puzzle(.medium, seed: 3)
        #expect(Generator.importPuzzle(good.clues) == .success(good))
        #expect(Generator.importPuzzle(Grid()) == .failure(.manySolutions))
        var clash = good.clues
        let (a, b) = (0..<9).filter { clash[$0] == 0 }.prefix(2).reduce(into: [Int]()) { $0.append($1) }.pair
        clash[a] = 1; clash[b] = 1
        #expect(Generator.importPuzzle(clash) == .failure(.conflict))
        var loose = good.clues
        for c in 0..<81 where loose[c] == 1 || loose[c] == 2 { loose[c] = 0 }
        #expect(Generator.importPuzzle(loose) == .failure(.manySolutions))
    }

    /// Guards the promise that a date or seed gives the same puzzle forever, on every platform.
    @Test func sharedVectors() throws {
        struct Vectors: Decodable {
            struct Seeded: Decodable { var difficulty: Difficulty, seed: UInt64, clues: Grid }
            struct Day: Decodable { var day: DayKey, difficulty: Difficulty, clues: Grid }
            var seeded: [Seeded], daily: [Day]
        }
        let url = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../shared/puzzle-vectors.json")
        let v = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
        #expect(v.seeded.count == 21 && v.daily.count == 14)
        for s in v.seeded { #expect(Generator.puzzle(s.difficulty, seed: s.seed).clues == s.clues) }
        for d in v.daily {
            #expect(Daily.difficulty(on: d.day) == d.difficulty)
            #expect(Daily.puzzle(on: d.day).clues == d.clues)
        }
    }
}

private extension [Int] { var pair: (Int, Int) { (self[0], self[1]) } }

@Suite struct LessonTests {
    @Test(arguments: Technique.allCases)
    func everyLessonHasAWorkingExample(_ t: Technique) throws {
        let e = try #require(LessonExample(t))
        let answer = try #require(BruteForce.solve(e.grid))
        #expect(e.step.technique == t)
        #expect(e.step.placements.allSatisfy { answer[$0.cell] == $0.digit })
        #expect(e.step.eliminations.allSatisfy { answer[$0.cell] != $0.digit })
    }
}

@Suite struct TutorialTests {
    @Test func everyStepIsTrueAndSolvable() {
        #expect(BruteForce.solve(Tutorial.clues) == Tutorial.answer)
        for step in Tutorial.steps {
            switch step.task {
            case .read: break
            case .enter(let cell):
                #expect(step.units.count == 1 && step.units[0].cells.contains(cell))
            case .find(let digit, let cell):
                let spots = step.units[0].cells.filter { Tutorial.clues.candidates(at: $0).has(digit) }
                #expect(spots == [cell], "\(step.title) must have exactly one place")
            case .note(let cell, let digits):
                #expect(Tutorial.clues.candidates(at: cell) == digits, "\(step.title) must match the real options")
            }
        }
    }
}
