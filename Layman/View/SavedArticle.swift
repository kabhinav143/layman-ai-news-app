//
//  SavedArticle.swift
//  Layman
//
//  Created by Abhinav Kumar on 23/04/26.
//


import Foundation

struct SavedArticle: Identifiable, Codable {
    let id = UUID()
    let userId: String
    let articleId: String
    let title: String
    let description: String?
    let imageUrl: String?
    let sourceUrl: String?
    let category: String?
    let savedAt: String?
}